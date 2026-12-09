# وثيقة عقد الربط الموحدة لواجهة برمجة التطبيقات (AgriTech Unified API Contract)

- **الإصدار المرجعي:** Unified v1.0 + v0.1 (الويب React + تطبيق الموبايل Flutter + حساسات ESP32)
- **عنوان الأساس (Base URL):** `http://127.0.0.1:8000/api/v1` (أو رابط AlwaysData في الإنتاج، كما هو معرّف في `.env.example` عبر `VITE_API_BASE_URL`)
- **التنسيق العام:** `application/json` (ما عدا رفع صور المنتجات عبر `multipart/form-data`)
- **مصادقة المستخدمين:** Laravel Sanctum Personal Access Tokens عبر ترويسة `Authorization: Bearer <token>`
- **مصادقة أجهزة ESP32:** ترويسة `X-Device-Key: <device_secret>`
- **مفتاح منع التكرار (Idempotency):**
  - في إنشاء الطلبات (الويب والموبايل): `X-Idempotency-Key: <uuid-v4>`
  - في مزامنة القراءات والتشخيصات (الموبايل/ESP32): حقل `client_event_id` (UUID v4) المحمي بقيد `UNIQUE` في قاعدة البيانات.

---

## 1. الترويسات القياسية وأكواد الحالة (Headers & Status Codes)

### الترويسات القياسية
| الترويسة | الاستخدام | متى تُرسل |
|---|---|---|
| `Accept` | `application/json` | إجباري في كل الطلبات (يمنع إعادة توجيه HTML في Laravel) |
| `Content-Type` | `application/json` أو `multipart/form-data` | عند إرسال Body (JSON أو رفع ملف صورة) |
| `Authorization` | `Bearer <sanctum_token>` | جميع المسارات المحمية (يقرأه React من `localStorage.agritech_auth_token`) |
| `X-Idempotency-Key` | `<uuid-v4>` | عند استدعاء `POST /orders` أو `POST /reservation-orders` لمنع تكرار الطلب عند إعادة المحاولة |
| `X-Device-Key` | `<raw_device_key>` | خاص بـ ESP32 في `POST /device/readings` فقط (مخزن كـ Hash في `device_keys`) |

### أكواد الحالة المعتمدة
| الكود | المعنى | سلوك الواجهة (`src/services/api.js`) والباك إند |
|---|---|---|
| `200 OK` | نجاح القراءة أو التحديث | يعيد JSON مع `data` (و`meta` للقوائم المرقّمة) |
| `201 Created` | نجاح الإنشاء | يعيد السجل المُنشأ والرسالة |
| `204 No Content` | نجاح الحذف أو تسجيل الخروج | استجابة فارغة (`api.js` يعيد `null` عند `status === 204`) |
| `401 Unauthorized` | التوكن مفقود أو منتهي أو بيانات الدخول خاطئة | `api.js` يحذف التوكن ويطلق حدث `agritech:unauthorized` |
| `403 Forbidden` | المستخدم مسجل ولكن لا يملك الصلاحية (`admin` / `farmer` / `buyer`) | يعيد `{ "message": "..." }` |
| `404 Not Found` | العنصر غير موجود أو غير مملوك للمستخدم | يعيد `{ "message": "..." }` |
| `409 Conflict` | تعارض (تكرار `username`/`email`/`phone` أو `serial_number` أو `client_event_id` أو مراجعة مكررة) | يعيد `{ "message": "..." }` |
| `422 Unprocessable Entity` | فشل التحقق من المدخلات | يعيد `{ "message": "...", "errors": { "field": ["..."] } }` |
| `429 Too Many Requests` | تجاوز حد الطلبات (`throttle:5,1` على المصادقة والطلبات) | يعيد `{ "message": "Too Many Attempts." }` مع `Retry-After` |

---

## 2. قرارات التوفيق بين واجهة الويب (`AgriTech_Web_API_v1.0.yaml` + `api.js`) والموبايل (`AgriTech_API_v0.1.yaml`)

1. **مسارات المصادقة الموحدة:**
   - واجهة React تستدعي مباشرة: `POST /register`, `POST /login`, `POST /logout`, `GET /me`.
   - مسودة الموبايل `v0.1` تستخدم البادئة `/auth/*`: `POST /auth/register`, `POST /auth/login`, `POST /auth/logout`, `GET /auth/me`.
   - **المطلوب في Laravel:** تسجيل المسارات الجذرية (`/register`, `/login`, `/logout`, `/me`) كمسارات أساسية متوافقة مع الويب، وإضافة مسارات `/auth/*` كـ aliases تشير لنفس الـ Controller.
   - **توافق حقول الاستجابة (`AuthContext.jsx`):** الواجهة تقرأ `res?.token || res?.data?.token || res?.access_token` و`res?.data?.user || res?.user || res?.data`. لذلك تُرجع استجابة المصادقة كلاً من `token` و`access_token` (أو `token` داخل `data`) و`token_type: "Bearer"` و`user`.
   - **تسجيل الدخول بالهاتف أو البريد:** الويب يرسل `{ phone, password }` بينما الموبايل قد يرسل `{ email, password }`. يدعم `LoginRequest` أياً من `phone` أو `email` (مع اشتراط وجود أحدهما مع `password`).
2. **حقول المنتجات ثنائية اللغة (`src/services/api.js` -> `formatApiProduct`):**
   - الواجهة تقرأ الحقول: `product_id`, `product_name_ar`, `product_name_en`, `product_name`, `price`, `available_quantity`, `weight`, `processing_method`, `agricultural_region`, `description`, `images` (`[{ image_id, image_url, is_primary }]`), `categories` (`[{ variety_id, variety_name, variety_description }]`), `farm_id`, `farmer_name`, `badge`, `is_reservable`.
3. **حقول الطلبات (`CartDrawer.jsx` و`api.js` -> `ordersApi` / `formatApiOrder`):**
   - الويب يرسل `POST /orders` بالحقول `{ type: "purchase" | "reservation", items: [{ product_id, quantity }], notes }`.
   - الموبايل يستخدم `POST /reservation-orders` بحقل `requested_quantity`.
   - **المطلوب:** جعل `/orders` و`/reservation-orders` يتشاركان نفس المنطق وقبول `quantity` أو `requested_quantity`، مع إلزام السيرفر بحساب `unit_price` و`total_price` حصرياً من جدول `products` وفرض الحالة الأولية `pending` من السيرفر.
4. **مسارات الحقول المؤجلة (`DEFERRED`):**
   - مسارا `GET /farms/{farm_id}/fields` و`POST /farms/{farm_id}/fields` مؤجلان في `AgriTech_API_v0.1.yaml` لعدم وجود جدول `fields` في قاعدة البيانات v1.2.0 ولا تُنفّذ الآن.

---

## المرحلة 1: مسارات الأولوية القصوى (واجهة React Web — المصادقة، المتجر، الطلبات، الإعدادات والدعم)

### 1.1 المصادقة والملف الشخصي (Authentication & Profile)

#### 1) `POST /api/v1/register` (Alias: `POST /api/v1/auth/register`)
- **الوصف:** تسجيل حساب جديد (مشتري `buyer` افتراضياً في الويب، أو `farmer` / `buyer` في الموبايل؛ يُمنع تمرير `admin` نهائياً).
- **الحماية:** عام (`security: []`) + Rate Limit `throttle:5,1`.
- **Request Body (JSON):**
```json
{
  "username": "ahmed_coffee",
  "first_name": "أحمد",
  "last_name": "اليماني",
  "email": "ahmed@example.com",
  "phone": "771234567",
  "password": "Password123!",
  "password_confirmation": "Password123!",
  "role": "buyer"
}
```
- **قواعد التحقق:** `username` (فريد، 3-60)، `first_name`، `last_name`، `email` (فريد)، `phone` (فريد، مطلوب للويب، 7-20 خانة)، `password` (لا يقل عن 8 أحرف ومطابق لـ `password_confirmation`)، `role` اختياري من `[buyer, farmer]` فقط (افتراضي `buyer` للويب). يتم إنشاء سجل مطابق في جدول `buyers` أو `farmers` تلقائياً داخل Transaction.
- **Response (`201 Created`):**
```json
{
  "message": "تم إنشاء الحساب بنجاح",
  "data": {
    "token": "1|laravel_sanctum_token_example",
    "access_token": "1|laravel_sanctum_token_example",
    "token_type": "Bearer",
    "user": {
      "user_id": 12,
      "username": "ahmed_coffee",
      "first_name": "أحمد",
      "last_name": "اليماني",
      "email": "ahmed@example.com",
      "phone": "771234567",
      "role": "buyer"
    }
  }
}
```
- **الأخطاء:** `409 Conflict` (تعارض هاتف/بريد/اسم مستخدم)، `422 Unprocessable Entity`، `429`.

#### 2) `POST /api/v1/login` (Alias: `POST /api/v1/auth/login`)
- **الوصف:** تسجيل الدخول وإصدار توكن Sanctum.
- **الحماية:** عام (`security: []`) + Rate Limit `throttle:5,1`.
- **Request Body (JSON):**
  - من الويب: `{ "phone": "771234567", "password": "Password123!" }`
  - من الموبايل: `{ "email": "ahmed@example.com", "password": "Password123!" }`
- **Response (`200 OK`):** نفس بنية `AuthResponse` في `/register`.
- **الأخطاء:** `401 Unauthorized` (بيانات الدخول غير صحيحة)، `422`، `429`.

#### 3) `POST /api/v1/logout` (Alias: `POST /api/v1/auth/logout`)
- **الوصف:** إلغاء التوكن الحالي (`$request->user()->currentAccessToken()->delete()`).
- **الحماية:** `Authorization: Bearer <token>`.
- **Response (`200 OK` أو `204 No Content`):**
```json
{
  "message": "تم تسجيل الخروج بنجاح"
}
```
- **الأخطاء:** `401 Unauthorized`.

#### 4) `GET /api/v1/me` (Alias: `GET /api/v1/auth/me`)
- **الوصف:** جلب بيانات المستخدم المصادق حالياً.
- **الحماية:** `Authorization: Bearer <token>`.
- **Response (`200 OK`):**
```json
{
  "data": {
    "user_id": 12,
    "username": "ahmed_coffee",
    "first_name": "أحمد",
    "last_name": "اليماني",
    "email": "ahmed@example.com",
    "phone": "771234567",
    "role": "buyer"
  }
}
```
- **الأخطاء:** `401 Unauthorized`.

#### 5) `PATCH /api/v1/users/me`
- **الوصف:** تحديث البيانات الأساسية للمستخدم (`username`, `first_name`, `last_name`, `phone`).
- **الحماية:** `Authorization: Bearer <token>`.
- **Response (`200 OK`):** يعيد `User` المحدّث داخل `data` (الأخطاء: `401`, `409`, `422`).

#### 6) `GET /api/v1/buyers/me` و`PATCH /api/v1/buyers/me`
- **الوصف:** قراءة/تحديث ملف المشتري (`buyer_id`, `user_id`, `buyer_name`, `phone`, `account_status` `[active, suspended, pending]`, `farmer_id`, `preferred_product_id`).
- **الحماية:** `Authorization: Bearer <token>` + دور `buyer` (`RoleMiddleware:buyer`).
- **Response (`200 OK`):** بيانات المشتري؛ الأخطاء: `401`, `403`, `422`.

#### 7) `GET /api/v1/farmers/me` و`PATCH /api/v1/farmers/me`
- **الوصف:** قراءة/تحديث ملف المزارع (`farmer_id`, `user_id`, `full_name`).
- **الحماية:** `Authorization: Bearer <token>` + دور `farmer` (`RoleMiddleware:farmer`).
- **Response (`200 OK`):** بيانات المزارع؛ الأخطاء: `401`, `403`, `422`.

---

### 1.2 المتجر والمنتجات والأصناف والمراجعات (Store, Products, Varieties & Reviews)

#### 8) `GET /api/v1/products`
- **الوصف:** استعراض قائمة منتجات البن اليمني مع الترقيم والبحث والتصفية (يستهلكه `productsApi.list` في `api.js`).
- **الحماية:** عام (`security: []`).
- **Query Parameters:**
  - `page` (integer, default `1`), `per_page` (integer, min `1`, max `100`, default `12`)
  - `search` أو `q` (string — بحث في الاسم والوصف والمنطقة)
  - `category` (string — تصفية حسب التصنيف/الصنف مثل `roasted`, `green`, `blends`, `haraz`, `matari`)
  - `agricultural_region` (string — تصفية حسب المنطقة الزراعية)
- **Response (`200 OK`):**
```json
{
  "data": [
    {
      "product_id": 1,
      "farm_id": 1,
      "farmer_name": "مزرعة الجبل",
      "product_name": "بن حراز مجفف طبيعي",
      "product_name_ar": "بن حراز مجفف طبيعي",
      "product_name_en": "Harazi Natural Sun-Dried",
      "description": "محصول موسمي مجفف بعناية على الأسرة المرتفعة في جبال حراز...",
      "price": 22.0,
      "available_quantity": 45,
      "weight": "250 جرام",
      "processing_method": "تحميص متوسط",
      "agricultural_region": "حراز - اليمن",
      "badge": "محاصيل مختصة",
      "is_reservable": true,
      "published_at": "2026-01-15T10:00:00Z",
      "images": [
        {
          "image_id": 1,
          "image_url": "/images/coffee-1.jpg",
          "is_primary": true
        }
      ],
      "categories": [
        {
          "variety_id": 1,
          "variety_name": "roasted",
          "variety_description": "بن محمص طازج"
        }
      ]
    }
  ],
  "meta": {
    "current_page": 1,
    "per_page": 12,
    "total": 8,
    "last_page": 1
  }
}
```

#### 9) `GET /api/v1/products/{product_id}`
- **الوصف:** تفاصيل منتج واحد (يستهلكه `productsApi.get(id)`).
- **الحماية:** عام (`security: []`).
- **Response (`200 OK`):** `{ "data": { ...Product } }`. الأخطاء: `404 Not Found`.

#### 10) `POST /api/v1/products` | `PATCH /api/v1/products/{product_id}` | `DELETE /api/v1/products/{product_id}`
- **الوصف:** إدارة المنتجات للمزارع (لمزارعه فقط عبر `ProductPolicy`) أو الأدمن.
- **الحماية:** `Authorization: Bearer <token>` (`farmer` | `admin`).
- **Request Body (`POST`/`PATCH`):** `farm_id` (مطلوب عند الإنشاء ومملوك للمزارع)، `product_name` (أو `product_name_ar`/`product_name_en`)، `description`، `price` (`numeric|min:0`)، `available_quantity` (`integer|min:0`)، `processing_method`، `agricultural_region`، `weight`، `badge`، `is_reservable`.
- **Responses:** `201 Created` (للإنشاء)، `200 OK` (للتحديث)، `204 No Content` (للحذف الناعم `softDeletes`)؛ الأخطاء: `401`, `403`, `404`, `422`.

#### 11) `POST /api/v1/products/{product_id}/images`
- **الوصف:** رفع صورة منتج بصيغة `multipart/form-data`؛ يحفظ السيرفر الصورة محلياً داخل التخزين العام المجاني في Laravel (`storage/app/public/products/`) المرتبط عبر `php artisan storage:link`، ويُرجع الرابط الكامل في `product_images.image_url` عبر `asset('storage/' . $path)`. (تأكد من ضبط `APP_URL=https://<project>.alwaysdata.net` في `.env` على السيرفر لتوليد روابط صحيحة مباشرة).
- **الحماية:** `Authorization: Bearer <token>` (مالك المزرعة أو `admin`).
- **Form Fields:** `image` (`file|required|mimes:jpg,jpeg,png,webp|max:2048`), `is_primary` (`boolean`, default `false`), `variety_id` (`integer|nullable`).
- **Response (`201 Created`):** `{ "data": { "image_id": 9, "product_id": 1, "variety_id": null, "image_url": "https://<project>.alwaysdata.net/storage/products/550e8400.jpg", "is_primary": true, "created_at": "..." } }`.
- **الأخطاء:** `401`, `403`, `404`, `422`.

#### 12) أصناف المنتج (Product Varieties)
- `GET /api/v1/products/{product_id}/varieties` (عام `200`)
- `GET /api/v1/products/{product_id}/varieties/{variety_id}` (عام `200` / `404`)
- `POST /api/v1/products/{product_id}/varieties` (`farmer`/`admin`: `{ variety_name, variety_description }` -> `201` / `403` / `422`)
- `PATCH /api/v1/products/{product_id}/varieties/{variety_id}` (`farmer`/`admin` -> `200` / `403` / `422`)
- `DELETE /api/v1/products/{product_id}/varieties/{variety_id}` (`farmer`/`admin` -> `204` / `403`)

#### 13) تقييمات المنتج (Product Reviews)
- `GET /api/v1/products/{product_id}/reviews` (عام، مرقّم `page`, `per_page` -> `200`)
- `POST /api/v1/products/{product_id}/reviews` (`buyer` فقط، تقييم واحد لكل مشتري ولكل منتج: `{ rating_stars (1..5), comment }` -> `201`, أو `409 Conflict` عند التكرار, `403`, `422`)
- `DELETE /api/v1/products/{product_id}/reviews/{review_id}` (صاحب التقييم أو `admin` -> `204` / `403` / `404`)

---

### 1.3 الطلبات والحجوزات (Orders & Reservations)

> **قاعدة أمنية إلزامية:** يقرأ السيرفر `price` و`available_quantity` من جدول `products` فقط، ويتجاهل أي أسعار يرسلها العميل، ويفحص المخزون داخل `DB::transaction()` مع تحديث `available_quantity`، ويمنح الحالة الأولية `pending` حصراً من السيرفر.

#### 14) `POST /api/v1/orders` (Alias: `POST /api/v1/reservation-orders`)
- **الوصف:** إنشاء طلب شراء (`purchase`) أو حجز محصول (`reservation`) كما يرسله `CartDrawer.jsx` عبر `ordersApi.create`.
- **الحماية:** `Authorization: Bearer <token>` (دور `buyer`) + `throttle:5,1` + ترويسة `X-Idempotency-Key` (موصى بها بشدة في الويب ومطلوبة لمنع التكرار).
- **Request Body (JSON):**
```json
{
  "type": "purchase",
  "items": [
    { "product_id": 1, "quantity": 2 },
    { "product_id": 5, "quantity": 1 }
  ],
  "notes": "تسليم في صنعاء - حدة"
}
```
*(ملاحظة توافق: يقبل السيرفر أيضاً `requested_quantity` كبديل عن `quantity` لتوافق الموبايل، وإذا أُعيد إرسال نفس `X-Idempotency-Key` للمستخدم نفسه يعاد الطلب السابق نفسه بدون إنشاء طلب جديد).*
- **Response (`201 Created`):**
```json
{
  "message": "تم إنشاء الطلب بنجاح",
  "data": {
    "order_id": 42,
    "type": "purchase",
    "order_status": "pending",
    "total_price": 74.0,
    "order_date": "2026-12-05T14:20:00Z",
    "notes": "تسليم في صنعاء - حدة",
    "items": [
      {
        "product_id": 1,
        "product_name": "بن حراز مجفف طبيعي",
        "quantity": 2,
        "unit_price": 22.0,
        "subtotal": 44.0
      },
      {
        "product_id": 5,
        "product_name": "بن حرازي لاهابي معالجة لاهوائية",
        "quantity": 1,
        "unit_price": 30.0,
        "subtotal": 30.0
      }
    ]
  }
}
```
- **الأخطاء:** `401`, `403`, `409 Conflict` (نقص المخزون أو تكرار idempotency قيد المعالجة), `422`, `429`.

#### 15) `GET /api/v1/orders` (Alias: `GET /api/v1/reservation-orders`)
- **الوصف:** عرض طلبات المشتري المصادق (أو طلبات منتجات المزارع في نسخة الموبايل، أو الكل للأدمن) عبر `ordersApi.list`.
- **الحماية:** `Authorization: Bearer <token>`.
- **Query Params:** `page`, `per_page`.
- **Response (`200 OK`):** `{ "data": [ ...Order ], "meta": { "current_page": 1, "per_page": 15, "total": 4, "last_page": 1 } }`.

#### 16) `GET /api/v1/orders/{order_id}` (Alias: `GET /api/v1/reservation-orders/{order_id}`)
- **الوصف:** عرض تفاصيل طلب واحد مملوك للمستخدم عبر `ordersApi.get(id)`.
- **الحماية:** `Authorization: Bearer <token>` + `OrderPolicy@view`.
- **Response (`200 OK`):** `{ "data": { ...Order } }`. الأخطاء: `401`, `403`, `404`.

#### 17) `PATCH /api/v1/orders/{order_id}/status` (Alias: `PATCH /api/v1/reservation-orders/{order_id}/status`)
- **الوصف:** تغيير حالة الطلب وفق الانتقالات المسموحة فقط:
  - `pending -> confirmed | cancelled`
  - `confirmed -> completed | cancelled`
  - (تُرفض أي محاولة لتعيين `pending` من العميل أو الانتقال من `completed`/`cancelled`).
- **الحماية:** `Authorization: Bearer <token>` + `OrderPolicy@updateStatus`.
- **Request Body:** `{ "order_status": "confirmed" }` (`confirmed` | `completed` | `cancelled`).
- **Response (`200 OK`):** `{ "data": { ...OrderFull } }`. الأخطاء: `401`, `403`, `404`, `422`.

---

### 1.4 إعدادات المنصة وتذاكر الدعم والاستفسارات (Settings & Support Tickets)

#### 18) `GET /api/v1/settings`
- **الوصف:** جلب إعدادات الواجهة والمظهر العامة (يستهلكه `settingsApi.get()`).
- **الحماية:** عام (`security: []`).
- **Response (`200 OK`):**
```json
{
  "data": {
    "platform_name": "AgriTech للبن اليمني",
    "logo_url": null,
    "theme": "light",
    "primary_color": "#5C3A21",
    "secondary_color": "#8C6239",
    "background_color": "#FAF7F2",
    "button_radius": 12,
    "updated_at": "2026-12-05T10:00:00Z"
  }
}
```

#### 19) `PUT /api/v1/admin/settings`
- **الوصف:** تحديث إعدادات المنصة (يستهلكه `settingsApi.update(payload)`).
- **الحماية:** `Authorization: Bearer <token>` + دور `admin` حصراً (`RoleMiddleware:admin`).
- **Request Body:** حقل واحد على الأقل من: `platform_name`, `logo_url`, `theme` (`light|dark|system`), `primary_color` (`^#[0-9A-Fa-f]{6}$`), `secondary_color`, `background_color`, `button_radius` (`0..40`).
- **Response (`200 OK`):** `{ "data": { ...Settings } }`. الأخطاء: `401`, `403`, `422`.

#### 20) تذاكر الدعم والاستفسارات (Support Tickets)
- `GET /api/v1/support-tickets` (`Authorization`, مرقّم `page`, `per_page`) -> قائمة تذاكر المستخدم الحالي (`200`).
- `POST /api/v1/support-tickets` (`Authorization`) -> إنشاء تذكرة/استفسار جديد:
  - Body: `{ "issue_type": "technical|billing|sensor|farm_management|other", "issue_details": "..." }`
  - Response `201`: `{ "data": { "ticket_id": 1, "user_id": 12, "issue_type": "technical", "issue_details": "...", "ticket_status": "open", "created_at": "...", "updated_at": "..." } }`
- `GET /api/v1/support-tickets/{ticket_id}` (`Authorization` + مالك التذكرة أو `admin`) -> `200` / `403` / `404`.
- `GET /api/v1/admin/support-tickets` (`admin` فقط) -> قائمة جميع التذاكر مع التصفية -> `200` / `403`.
- `PATCH /api/v1/admin/support-tickets/{ticket_id}/status` (`admin` فقط): `{ "ticket_status": "open|in_progress|resolved|closed" }` -> `200` / `403` / `404` / `422`.

---

## المرحلة 2: مسارات تطبيق الموبايل (Flutter) وإنترنت الأشياء (ESP32) والذكاء الاصطناعي (TFLite)

### 2.1 المزارع والحساسات ومفاتيح الأجهزة (Farms, Sensors & Device Keys)

| Method & Endpoint | الدور والصلاحية | المدخلات الأساسية | المخرجات والحالات |
|---|---|---|---|
| `GET /api/v1/farms` | `farmer` (مزارعه) / `admin` | `?page=1&per_page=20` | `200` قائمة المزارع مع `meta`؛ `401` |
| `POST /api/v1/farms` | `farmer` / `admin` | `farm_name`, `governorate`, `district`, `address?`, `crop_type?` | `201` سجل `Farm`؛ `401`, `422` |
| `GET /api/v1/farms/{farm_id}` | مالك المزرعة / `admin` | `farm_id` في المسار | `200` `Farm`؛ `403`, `404` |
| `PATCH /api/v1/farms/{farm_id}` | مالك المزرعة / `admin` | حقول `FarmWrite` | `200`؛ `403`, `404`, `422` |
| `DELETE /api/v1/farms/{farm_id}` | مالك المزرعة / `admin` | يحذف ناعماً (`softDeletes`) مراعياً سياسة الاحتفاظ | `204`؛ `403`, `404` |
| `GET /api/v1/farms/{farm_id}/sensors` | مالك المزرعة / `admin` | `farm_id` | `200` مصفوفة `Sensor` |
| `POST /api/v1/farms/{farm_id}/sensors` | مالك المزرعة / `admin` | `serial_number`, `sensor_type`, `unit_of_measure`, `description?`, `installation_date?` | `201` `Sensor`؛ `409 Conflict` عند تكرار `serial_number`؛ `422` |
| `GET /api/v1/sensors/{sensor_id}` | مالك المزرعة / `admin` | `sensor_id` | `200`؛ `403`, `404` |
| `PATCH /api/v1/sensors/{sensor_id}` | مالك المزرعة / `admin` | `sensor_type?`, `description?`, `unit_of_measure?`, `status?` (`active\|inactive\|maintenance\|error`) | `200`؛ `403`, `422` |
| `DELETE /api/v1/sensors/{sensor_id}` | مالك المزرعة / `admin` | يحذف/يعطل الحساس مع احترام سياسة بقاء القراءات | `204`؛ `403`, `404` |
| `POST /api/v1/admin/sensors/{sensor_id}/device-key` | `admin` فقط | يولّد مفتاح عشوائي ويخزن الـ Hash في `device_keys` | `201` يعرض المفتاح الخام **مرة واحدة فقط**؛ `403`, `404` |
| `DELETE /api/v1/admin/sensors/{sensor_id}/device-key` | `admin` فقط | يضبط `device_keys.revoked = 1` | `204`؛ `403`, `404` |
| `GET/POST /api/v1/farms/{farm_id}/fields` | **مؤجل (DEFERRED)** | لا يوجد جدول `fields` في SQL v1.2.0 | غير مفعّل في هذا الإصدار |

### 2.2 قراءات ESP32 والمزامنة والقواعد الزراعية والتوصيات (Telemetry, Batch Sync, Rules & Recommendations)

#### 21) `POST /api/v1/device/readings` (إرسال مباشر من ESP32)
- **الحماية:** `X-Device-Key: <raw_device_key>` (لا يقبل توكن مستخدم). يتحقق السيرفر من تطابق الـ Hash مع `device_keys` وعدم انتهاء الصلاحية أو الإلغاء (`revoked = 0`) ومن تطابق `serial_number`.
- **Request Body:**
```json
{
  "client_event_id": "550e8400-e29b-41d4-a716-446655440000",
  "serial_number": "ESP32-HARAZ-001",
  "temperature": 26.4,
  "air_humidity": 68.5,
  "soil_humidity": 42.1,
  "reading_timestamp": "2026-12-05T12:30:00Z"
}
```
- **المعالجة التلقائية:** يطابق السيرفر القراءة مع `agricultural_rules` ويولّد توصية في `agricultural_recommendations` وإشعاراً في `notifications` عند تجاوز الحدود.
- **Response (`201 Created`):** `{ "success": true, "data": { "reading_id": 105, "sensor_id": 3, "accepted": true, "duplicate": false, "recommendation": "..." } }`.
- **الأخطاء:** `401 Unauthorized` (مفتاح جهاز غير صالح/ملغى)، `409 Conflict` (تكرار `client_event_id`)، `422`.

#### 22) `POST /api/v1/sensor-readings/batch` (مزامنة طابور الموبايل Offline-First)
- **الحماية:** `Authorization: Bearer <token>` (`farmer` مالك الحساسات).
- **Request Body:** `{ "readings": [ ReadingIngest, ... ] }`.
- **Response (`200 OK`):** نتائج تفصيلية لكل عنصر (`accepted`, `duplicate`, أو `rejected` بدون إسقاط الدفعة كاملة) مع تسجيل العملية في `sync_logs` (`422` إذا كان الهيكل الأساسي غير صالح).

#### 23) قراءات وتوصيات وقواعد إضافية
- `GET /api/v1/sensors/{sensor_id}/readings` (`farmer` مالك / `admin`) — Params: `from`, `to`, `page` -> `200` قراءات مرقّمة.
- `GET /api/v1/farms/{farm_id}/readings/latest` (`farmer` مالك / `admin`) -> `200` آخر قراءة لكل حساس في المزرعة.
- `GET /api/v1/farms/{farm_id}/recommendations` (`farmer` مالك / `admin`, Params: `page`, `per_page`) -> `200` قائمة `AgriRecommendation`.
- `GET /api/v1/agricultural-rules` (`Authorization`) -> `200` القواعد الزراعية المعتمدة.
- `POST /api/v1/admin/agricultural-rules` (`admin` فقط) -> `201` إنشاء قاعدة جديدة (`rule_name`, `metric_type`, `min_threshold`, `max_threshold`).
- `PATCH /api/v1/admin/agricultural-rules/{rule_id}` (`admin` فقط) -> `200` تحديث الحدود.

### 2.3 الأمراض وتشخيصات الذكاء الاصطناعي المحلية (Diseases & Local TFLite Diagnoses)

#### 24) `GET /api/v1/diseases` و`GET /api/v1/diseases/{disease_id}`
- **الحماية:** `Authorization: Bearer <token>`.
- **Response (`200 OK`):** قائمة الأمراض أو تفاصيل المرض (`disease_id`, `name_ar`, `name_en`, `scientific_name`, `description`) مع مصفوفة `treatments` (`treatment_id`, `treatment_name`, `treatment_type`, `reference_source`). الخطأ: `404`.

#### 25) `GET /api/v1/diagnoses` و`POST /api/v1/diagnoses` و`GET/DELETE /api/v1/diagnoses/{case_id}`
- **الوصف:** يشغّل تطبيق Flutter نموذج `coffee_model_adapted_v5.tflite` محلياً على الهاتف (Offline) ثم يرفع نتيجة التشخيص إلى السيرفر، والصورة إن وُجدت تُحفظ عبر التخزين العام المجاني في Laravel (`storage/app/public/diagnoses/` عبر `php artisan storage:link`) ويُخزن رابطها الكامل المُنشأ عبر `asset('storage/' . $path)` في حقل `image_url` (يتطلب ضبط `APP_URL=https://<project>.alwaysdata.net` في `.env`).
- **الحماية:** `Authorization: Bearer <token>` (المزارع لمزارعه فقط).
- **Request Body (`POST /diagnoses`):**
```json
{
  "client_event_id": "7f9c24e1-1122-4333-8444-556677889900",
  "farm_id": 1,
  "disease_id": 2,
  "predicted_label": "Leaf Rust",
  "confidence_score": 0.94,
  "model_version": "v5-tta",
  "detected_at": "2026-12-05T11:15:00Z",
  "image_url": "https://<project>.alwaysdata.net/storage/diagnoses/leaf-7f9c24e1.jpg"
}
```
  *(ملاحظة: `disease_id = null` مسموح فقط عندما تكون النتيجة `Healthy`؛ وعند تكرار `client_event_id` يعيد السيرفر `409 Conflict` أو يعالج الـ idempotency بأمان).*
- **Responses:** `200` (جلب)، `201` (حفظ)، `204` (حذف ناعم عبر `DELETE /diagnoses/{case_id}`)؛ الأخطاء: `401`, `403`, `404`, `409`, `422`.

### 2.4 الإشعارات ولوحة الإدارة (Notifications & Admin Dashboard)

- `GET /api/v1/notifications` (`Authorization`, `page`, `per_page`) -> `200` إشعارات المستخدم (`notification_id`, `title`, `message`, `notification_type` `[inquiry|reservation_order|sensor_alert|disease_alert|system]`, `read_status` `[read|unread]`, `notification_timestamp`, `reference_id`).
- `PATCH /api/v1/notifications/{notification_id}/read` (`Authorization`, المالك فقط) -> `200` تحديث `read_status = 'read'`.
- `GET /api/v1/admin/dashboard/summary` (`admin` فقط) -> `200` إحصائيات لوحة التحكم (عدد المستخدمين، المزارع، الطلبات، الإيرادات، التذاكر المفتوحة).
- `GET /api/v1/admin/users` (`admin` فقط, `page`, `per_page`, `?role=admin|farmer|buyer`) -> `200` قائمة المستخدمين المرقّمة.

---

## 3. ملخص مسارات الحذف الناعم (Soft Deletes) والسياسات
- الحذف على `farms`, `products`, `users`, `reservation_orders`, `disease_case_logs` يستخدم `softDeletes()` في Laravel (`deleted_at`) لحماية سلامة السجلات التاريخية والفواتير والتتبع الزراعي.
- مسارات الإلغاء/الحذف العامة تعود بكود `204 No Content` عند النجاح مع الحفاظ على السجل داخلياً عند وجود سجلات مرتبطة.
