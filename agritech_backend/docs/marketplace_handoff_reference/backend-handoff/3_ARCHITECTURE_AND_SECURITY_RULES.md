# قواعد المعمارية والأمان والنشر للباك إند (Architecture, Security & Deployment Rules)

تُعدّ هذه الوثيقة مرجعاً هندسياً إلزامياً لمطوّرة الباك إند (Laravel + SQLite + Laravel Public Storage، مع حصر Firebase في المصادقة فقط على باقة Spark المجانية) لضمان التوافق الأمني والمعماري مع واجهة الويب (React)، تطبيق الموبايل (Flutter)، وأجهزة إنترنت الأشياء (ESP32).

---

## 1. صلاحيات الوصول والتحكم المبني على الأدوار (RBAC & Policies)

### أ. تعريف الأدوار ومنع تصعيد الصلاحيات (Privilege Escalation)
- الأدوار المعتمدة في النظام: `admin`, `farmer`, `buyer`.
- مسار التسجيل العام (`POST /api/v1/register` و`POST /api/v1/auth/register`) يقبل `buyer` أو `farmer` فقط (مع افتراض `buyer` للويب). يُمنع قبول `role = admin` من الواجهة العامة منعاً باتاً؛ حسابات `admin` تُنشأ عبر Seeder أو مباشرة من قاعدة البيانات.
- يجب حماية المسارات بطبقتين:
  1. **`RoleMiddleware` (`role:admin`, `role:farmer`, `role:buyer`)** للتحقق من الدور على مستوى الـ Route.
  2. **Laravel Policies** للتحقق من ملكية السجل (IDOR Protection).

### ب. مصفوفة الصلاحيات والـ Policies المطلوبة
| المورد (Model) | الـ Policy | قواعد الملكية والصلاحيات |
|---|---|---|
| `Farm` | `FarmPolicy` | العرض/التعديل/الحذف فقط للمزارع المالك (`$farm->user_id === $user->user_id`) أو `admin`. |
| `Sensor` | `SensorPolicy` | فقط مالك المزرعة التي يتبعها الحساس أو `admin`. |
| `Product` | `ProductPolicy` | القراءة متاحة للجميع؛ الإنشاء/التعديل/الحذف/رفع الصور/إدارة الأصناف فقط لمالك المزرعة (`farmer`) أو `admin`. |
| `ReservationOrder` | `OrderPolicy` | المشتري يرى طلباته فقط؛ المزارع يرى طلبات منتجاته فقط؛ التعديل على الحالة وفق الانتقالات المسموحة (`pending -> confirmed\|cancelled`, `confirmed -> completed\|cancelled`). |
| `DiseaseCaseLog` | `DiagnosisPolicy` | المزارع يرى ويحفظ ويحذف تشخيصات مزارعه فقط؛ لا يسمح بالوصول لتشخيصات مزارع الآخرين. |
| `SupportTicket` | `SupportTicketPolicy` | المستخدم يرى تذاكره فقط؛ تغيير حالة التذكرة وقائمة الإدارة عبر `/admin/support-tickets` محصورة بـ `admin`. |
| `Notification` | `NotificationPolicy` | القراءة والتحديد كمقروء (`read`) محصورة بصاحب الإشعار فقط (`$n->user_id === $user->user_id`). |
| `ProductReview` | `ReviewPolicy` | الإنشاء لـ `buyer` فقط (مرة واحدة لكل منتج)؛ الحذف لصاحب المراجعة أو `admin`. |
| `Settings` & `Rules` & `DeviceKeys` | `RoleMiddleware:admin` | تعديل إعدادات المنصة، القواعد الزراعية، وإصدار/إلغاء مفاتيح `device_keys` محصور بـ `admin`. |

---

## 2. أمن المعاملات المالية والطلبات (Server-Side Pricing & Stock Integrity)

- **يُمنع منعاً باتاً الوثوق بأي سعر أو إجمالي مرسل من العميل** (React أو Flutter).
- عند استلام `POST /api/v1/orders` (أو `/reservation-orders`):
  1. يبحث السيرفر عن `X-Idempotency-Key` للمشتري الحالي في `reservation_orders(buyer_id, idempotency_key)`؛ إن وُجد يعيد الطلب السابق نفسه بدلاً من تكرار العملية.
  2. يبدأ `DB::transaction(...)` ويقرأ كل منتج من جدول `products` مباشرة.
  3. يتحقق من توفر الكمية (`available_quantity >= quantity`)؛ عند عدم الكفاية يُرجع `409 Conflict` أو `422` ويلغي المعاملة (`ROLLBACK`).
  4. يحسب `unit_price = $product->price` و`subtotal = unit_price * quantity` و`total_price = sum(subtotal)` على السيرفر حصراً.
  5. يفرض الحالة الأولية `order_status = 'pending'` على السيرفر دائماً، ويخصم `available_quantity` ذرياً.
- **ملاحظة:** المنصة لا تستخدم بوابات دفع إلكتروني حالياً (بناءً على قواعد المشروع: الإتمام يتم بالتسليم اليدوي/التواصل عبر واتساب بعد تسجيل الطلب في الـ API).

---

## 3. معمارية تخزين الصور والتحقق من الملفات (Laravel Public Storage المجاني)

### أ. المزوّد الرسمي المجاني للتخزين (`storage/app/public`)
- **قاعدة بيانات SQLite تخزن روابط (`image_url`) فقط، ولا تخزن أبداً الملفات الثنائية (BLOB).**
- **المزوّد الرسمي والمجاني المعتمد:** التخزين العام في Laravel داخل `storage/app/public/` (مثل `storage/app/public/products/` و`storage/app/public/diagnoses/`) مع تفعيل الرابط الرمزي عبر `php artisan storage:link`.
- **حظر الاعتماد على Firebase Storage:** يُلغى نهائياً أي اشتراط لاستخدام Firebase Storage لأن تفعيله يتطلب الترقية إلى باقة Blaze المدفوعة؛ يقتصر دور Firebase في المشروع حصرياً على **Firebase Authentication** (تسجيل الدخول بحساب Google) على باقة **Spark المجانية** فقط.
- **بناء وإرجاع رابط الصورة (`image_url`):**
  ```php
  $path = $request->file('image')->store('products', 'public'); // أو 'diagnoses'
  $imageUrl = asset('storage/' . $path);
  ```
  ثم يُخزن الرابط الكامل `$imageUrl` في:
  - `product_images.image_url`
  - `disease_case_logs.image_url`
- **تنبيه مهم جداً (`APP_URL`):** يجب ضبط `APP_URL=https://<project>.alwaysdata.net` في ملف `.env` على السيرفر الإنتاجي (بدون شرطة مائلة أخيرة) حتى تُرجع دالة `asset('storage/' . $path)` الرابط الكامل الصحيح وتعمل الصور مباشرة في المتصفح وتطبيق Flutter دون الرجوع إلى `http://localhost`.

### ب. قواعد التحقق من الرفع (`POST /products/{product_id}/images`)
```php
$request->validate([
    'image'      => ['required', 'file', 'image', 'mimes:jpg,jpeg,png,webp', 'max:2048'],
    'is_primary' => ['sometimes', 'boolean'],
    'variety_id' => ['nullable', 'integer', 'exists:product_categories,variety_id'],
]);
```
- الحد الأقصى المسموح للملف: **2048 كيلوبايت (2 ميجابايت)**.
- الامتدادات المسموحة فقط: `jpg, jpeg, png, webp` (رفض `svg`, `php`, أو أي ملفات تنفيذية).
- إعادة تسمية الملف عشوائياً (UUID) عند الحفظ وعدم استخدام الاسم الأصلي للملف.

---

## 4. سياسة الاحتفاظ بالبيانات والحذف الناعم (Retention Policy & Soft Deletes)

### أ. الحذف الناعم (`softDeletes()`)
تُفعَّل سمة `Illuminate\Database\Eloquent\SoftDeletes` (عمود `deleted_at`) على النماذج الخمسة التالية لحماية سلامة الفواتير والتتبع التاريخي:
1. `User` (`users`)
2. `Farm` (`farms`)
3. `Product` (`products`)
4. `ReservationOrder` (`reservation_orders`)
5. `DiseaseCaseLog` (`disease_case_logs`)

### ب. تنظيف قراءات الحساسات (`sensor_readings`) عبر Laravel Scheduler
- بما أن أجهزة ESP32 ترسل قراءات دورية متكررة، يزداد حجم `sensor_readings` مع الوقت.
- يُضاف أمر Artisan مجدول (`app/Console/Commands/PruneOldSensorReadings.php`) يُشغَّل يومياً في `routes/console.php` لحذف أو أرشفة القراءات الأقدم من نافذة الاحتفاظ المعتمدة (مثلاً **90 يوماً** للقراءات العادية التي لا ترتبط بتوصية حرجة أو بعد تفريغها/تلخيصها).
- تُضبط `agricultural_recommendations.reading_id` أو سياسة التنظيف بحيث لا تكسر قيود `FOREIGN KEY`.

---

## 5. معمارية المزامنة دون اتصال (Flutter Offline-First <-> Laravel REST API)

- **لا يوجد مزامنة مباشرة مع Firestore.** مصدر الحقيقة الموحد هو **Laravel REST API + SQLite**.
- يعمل تطبيق Flutter وفق الآلية التالية:
  1. يحفظ قراءات الحساسات المحلية أو تشخيصات نموذج `coffee_model_adapted_v5.tflite` داخل **SQLite المحلي على الهاتف** مع توليد معرف فريد محلي (`local_uuid` / `client_event_id` بصيغة UUID v4).
  2. عند عودة الإنترنت، يرسل التطبيق الدفعات إلى:
     - `POST /api/v1/sensor-readings/batch` (قراءات الحساسات)
     - `POST /api/v1/diagnoses` (سجلات التشخيص + رابط الصورة بعد رفعها)
     - `POST /api/v1/orders` مع ترويسة `X-Idempotency-Key: <uuid>` (إنشاء الطلبات)
  3. يعتمد Laravel على قيود `UNIQUE` على `client_event_id` (في `sensor_readings` و`disease_case_logs`) و`idempotency_key` (في `reservation_orders`) لمنع الازدواجية، ويسجل كل دفعة مزامنة في جدول `sync_logs`.
  4. في استجابة `/sensor-readings/batch` (HTTP `200`)، يُرجع السيرفر حالة كل عنصر على حدة (`accepted`, `duplicate`, `rejected`) حتى يتمكن Flutter من مسح العناصر المقبولة والمكررة من طابوره المحلي فقط وإبقاء المرفوضة للمراجعة.

---

## 6. حماية المدخلات، تحديد المعدل، والـ Mass Assignment

1. **Mass Assignment (`$fillable`):**
   - يُمنع استخدام `protected $guarded = [];` في جميع النماذج.
   - يجب تعريف `protected $fillable = [...]` صراحةً واستبعاد الأعمدة الحساسة (`role`, `order_status`, `total_price`, `unit_price`, `account_status`, `key_hash`) من التعيين التلقائي في الطلبات العامة.
2. **تحديد معدل الطلبات (Rate Limiting):**
   - تطبيق `throttle:5,1` (5 محاولات في الدقيقة) على:
     - `POST /api/v1/register` و`/auth/register`
     - `POST /api/v1/login` و`/auth/login`
     - `POST /api/v1/orders` و`/reservation-orders`
   - تطبيق حدود مناسبة على `POST /api/v1/device/readings` لحماية قاعدة البيانات من الإغراق من أجهزة ESP32.
3. **أمن مفاتيح ESP32 (`device_keys`):**
   - يُخزَّن المفتاح في `device_keys.key_hash` باستخدام `hash('sha256', $rawKey)` (أو Hash آمن سريع التحقق) ولا يُخزَّن المفتاح الخام أبداً.
   - يُعرض المفتاح الخام للمسؤول مرة واحدة فقط عند التوليد via `POST /admin/sensors/{sensor_id}/device-key`.

---

## 7. إعدادات CORS وFirebase والنشر على AlwaysData

### أ. إعداد `config/cors.php` في Laravel
يجب حصر الوصول للنطاقين المعتمدين فقط (عدم ترك `'allowed_origins' => ['*']` في الإنتاج):
```php
return [
    'paths' => ['api/*', 'sanctum/csrf-cookie'],
    'allowed_methods' => ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    'allowed_origins' => [
        'https://agritech-coffee-web.vercel.app',
        'http://localhost:5173',
    ],
    'allowed_origins_patterns' => [],
    'allowed_headers' => ['Content-Type', 'Authorization', 'Accept', 'X-Idempotency-Key', 'X-Requested-With'],
    'exposed_headers' => [],
    'max_age' => 3600,
    'supports_credentials' => false,
];
```

### ب. نطاقات Firebase Authentication المعتمدة (باقة Spark المجانية فقط)
يقتصر استخدام Firebase في المشروع على **Firebase Authentication (تسجيل الدخول بحساب Google)** فقط على باقة **Spark المجانية** (دون استخدام Firebase Storage أو Firestore). يجب التأكد من إضافة النطاقات التالية في **Firebase Console -> Authentication -> Settings -> Authorized domains**:
- `agritech-coffee-web.vercel.app`
- `localhost` (للتطوير عبر `http://localhost:5173`)
- نطاق الـ Backend الفعلي على AlwaysData (مثل `<project>.alwaysdata.net`)

### ج. قائمة تحقق النشر على AlwaysData (Production Deployment Checklist)
1. **مسار الجذر (Web Root):** توجيه الموقع في لوحة AlwaysData إلى مجلد `public/` داخل مشروع Laravel (وليس جذر المشروع لحماية `.env` و`database.sqlite`).
2. **ملف `.env` على السيرفر:**
   - `APP_ENV=production`
   - `APP_DEBUG=false`
   - `APP_URL=https://<project>.alwaysdata.net` **(إلزامي لكي تعمل روابط الصور المُرجعة عبر `asset('storage/' . $path)` مباشرة)**
   - `DB_CONNECTION=sqlite`
   - `DB_DATABASE=/home/<account>/agritech-backend/database/database.sqlite`
   - التأكد من صلاحيات الكتابة للمجلد الحاوي لقاعدة البيانات لكي يتمكن SQLite من إنشاء ملفات `-wal` و`-shm`، وصلاحيات الكتابة على `storage/app/public/`.
3. **تنفيذ الأوامر بعد الرفع:**
   ```bash
   composer install --no-dev --optimize-autoloader
   php artisan key:generate
   php artisan migrate --seed --force
   php artisan storage:link
   php artisan config:cache
   php artisan route:cache
   ```
4. **المهام المجدولة والطابور:** إعداد Cron Job على AlwaysData لتشغيل `php /path/to/artisan schedule:run >> /dev/null 2>&1` كل دقيقة لتشغيل تنظيف القراءات والمهام الخلفية في `jobs`.
5. **أمن الأسرار:** يُمنع منعاً باتاً تضمين ملف `.env` أو مفاتيح Firebase JSON الخاصة (Service Account) داخل حزمة التسليم أو مستودع Git.
