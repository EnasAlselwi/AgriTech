# دليل مخطط قاعدة البيانات الموحد (24 جدولاً — SQLite + Laravel)

يُوثّق هذا الدليل مخطط قاعدة البيانات الموحد في الملف [2_DATABASE_SCHEMA_24_TABLES.sql](./2_DATABASE_SCHEMA_24_TABLES.sql)، والذي يضم **21 جدولاً أساسياً** من `AgriTech_Complete_Database.sql` (الإصدار v1.2.0) مضافاً إليها **3 جداول تكميلية لنظام Laravel** ليصبح المجموع **24 جدولاً** متوافقاً بالكامل مع React Web وتطبيق Flutter وأجهزة ESP32.

---

## 1. إعدادات محرك SQLite المعتمدة في Laravel (`config/database.php`)

لضمان أعلى أداء ومنع تعارض القفل (`database is locked`) وحفظ سلامة العلاقات عند العمل المتزامن في SQLite 3.35+:

```sql
PRAGMA journal_mode = WAL;
PRAGMA synchronous = NORMAL;
PRAGMA foreign_keys = ON;
```

في Laravel 11+ / `config/database.php` لاتصال `sqlite`:
- ضبط `'foreign_key_constraints' => true`
- تفعيل WAL عند تهيئة الاتصال عبر `PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;` أو ضبط `busy_timeout = 5000`.

---

## 2. جرد الجداول الـ 24 كاملة

### المجموعة أ: المستخدمون والأدوار (Users & Profiles)
| # | الجدول | المفتاح الأساسي | الوظيفة والعلاقات الرئيسية |
|---|---|---|---|
| 1 | `users` | `user_id` | الحسابات الرئيسية (`admin`, `farmer`, `buyer`)، يحتوي `deleted_at` للحذف الناعم. |
| 2 | `farmers` | `farmer_id` | ملف المزارع المرتبط بـ `users(user_id)` (علاقة 1:1 فريدة). |
| 15 | `buyers` | `buyer_id` | ملف المشتري المرتبط بـ `users(user_id)` (1:1)، ويرتبط اختيارياً بـ `farmers` و`products(preferred_product_id)`. |

### المجموعة ب: المزارع والحساسات والقراءات (Farms, ESP32 & Telemetry)
| # | الجدول | المفتاح الأساسي | الوظيفة والعلاقات الرئيسية |
|---|---|---|---|
| 3 | `farms` | `farm_id` | بيانات المزارع والموقع والمحصول؛ مرتبطة بـ `users(user_id)` و`farmers(farmer_id)`، تدعم `deleted_at`. |
| 4 | `sensors` | `sensor_id` | أجهزة الاستشعار المسجلة لكل مزرعة (`farms.farm_id`)، مع `serial_number` فريد. |
| 21 | `device_keys` | `key_id` | مفاتيح مصادقة ESP32 المشفرة (`key_hash UNIQUE`)؛ مرتبطة بـ `sensors(sensor_id)` لترويسة `X-Device-Key`. |
| 5 | `agricultural_rules` | `rule_id` | قواعد العتبات (`min_threshold`, `max_threshold`) حسب `metric_type` لمطابقة القراءات. |
| 6 | `sensor_readings` | `reading_id` | قراءات الحرارة ورطوبة الهواء والتربة المرتبطة بـ `sensors` و`agricultural_rules` مع `client_event_id UNIQUE`. |
| 7 | `agricultural_recommendations` | `recommendation_id` | توصيات زراعية آلية تُولّد من `sensor_readings(reading_id)` و`agricultural_rules(rule_id)`. |

### المجموعة ج: الأمراض وتشخيصات الذكاء الاصطناعي (Diseases & TFLite AI)
| # | الجدول | المفتاح الأساسي | الوظيفة والعلاقات الرئيسية |
|---|---|---|---|
| 8 | `diseases` | `disease_id` | دليل أمراض البن (`name_ar`, `name_en`, `scientific_name`, `description`). |
| 9 | `treatments` | `treatment_id` | دليل العلاجات الكيميائية والعضوية والوقائية والمصادر المرجعية. |
| 10 | `disease_treatments` | `(disease_id, treatment_id)` | جدول ربط متعدد لمتعدد (M:N) بين `diseases` و`treatments`. |
| 11 | `disease_case_logs` | `case_id` | سجلات تشخيص TFLite المحلية (`predicted_label`, `confidence_score`, `model_version`, `image_url`, `client_event_id UNIQUE`, `deleted_at`). |

### المجموعة د: المتجر، المنتجات، الطلبات، والتذاكر (Store, Orders & Support)
| # | الجدول | المفتاح الأساسي | الوظيفة والعلاقات الرئيسية |
|---|---|---|---|
| 12 | `products` | `product_id` | منتجات البن المربوطة بـ `farms(farm_id)`؛ موسعة بحقول الويب (`product_name_ar`, `product_name_en`, `weight`, `badge`, `is_reservable`) و`deleted_at`. |
| 13 | `product_categories` | `variety_id` | أصناف/تصنيفات المنتج المرتبطة بـ `products(product_id)` (`roasted`, `green`, `haraz`, `matari`, `blends`...). |
| 14 | `product_images` | `image_id` | روابط صور المنتجات (URL فقط من التخزين العام في Laravel عبر `asset('storage/' . $path)`) مع فهرس يضمن صورة أساسية واحدة `is_primary`. |
| 17 | `reservation_orders` | `order_id` | طلبات الشراء والحجز المرتبطة بـ `buyers(buyer_id)`؛ موسعة بـ `order_type`, `notes`, `idempotency_key`, `deleted_at`. |
| 18 | `order_details` | `order_item_id` | بنود الطلب المرتبطة بـ `reservation_orders(order_id)` و`products(product_id)` مع `requested_quantity` و`unit_price`. |
| 19 | `product_reviews` | `review_id` | تقييمات المشترين (`1..5`) مرتبطة بـ `products` و`buyers` و`users`. |
| 16 | `notifications` | `notification_id` | إشعارات المستخدم (`inquiry`, `reservation_order`, `sensor_alert`, `disease_alert`, `system`). |
| 20 | `support_tickets` | `ticket_id` | تذاكر الدعم والاستفسارات (`open`, `in_progress`, `resolved`, `closed`) مرتبطة بـ `users(user_id)`. |

### المجموعة هـ: الجداول التكميلية الثلاثة لـ Laravel (22 - 24)
| # | الجدول | المفتاح الأساسي | الوظيفة والعلاقات الرئيسية |
|---|---|---|---|
| 22 | `personal_access_tokens` | `id` | تخزين وإلغاء توكنات Laravel Sanctum للمستخدمين (`token UNIQUE`, `tokenable_type`, `tokenable_id`). |
| 23 | `jobs` | `id` | طابور المهام الخلفية (Database Queue) لمعالجة الإشعارات، التنظيف الدوري، والمهام غير المتزامنة. |
| 24 | `sync_logs` | `sync_id` | سجل وتدقيق عمليات المزامنة بين SQLite المحلي في Flutter وLaravel API (`user_id -> users.user_id`, `client_event_id`, `local_uuid`). |

---

## 3. القيود الفريدة (UNIQUE Constraints) وسلامة البيانات

| الجدول | العمود / التركيبة الفريدة | الغرض المعماري |
|---|---|---|
| `users` | `username` | تفرد اسم المستخدم |
| `users` | `email` (`COLLATE NOCASE`) | تفرد البريد الإلكتروني بغض النظر عن حالة الأحرف |
| `users` | `uq_users_phone` على `phone WHERE phone IS NOT NULL` | تفرد رقم الهاتف المطلوب لتسجيل الدخول والتسجيل في React Web |
| `farmers` | `user_id` | علاقة 1:1 صارمة بين المستخدم وملف المزارع |
| `buyers` | `user_id` | علاقة 1:1 صارمة بين المستخدم وملف المشتري |
| `sensors` | `serial_number` | منع تسجيل نفس جهاز ESP32 مرتين |
| `device_keys` | `key_hash` | ضمان عدم تكرار بصمة مفتاح الجهاز |
| `sensor_readings` | `client_event_id` | منع تكرار القراءات عند المزامنة أو إعادة إرسال ESP32 |
| `disease_case_logs` | `client_event_id` | منع تكرار رفع نفس تشخيص TFLite من الموبايل |
| `product_images` | `uq_product_images_one_primary` على `(product_id) WHERE is_primary = 1` | ضمان صورة أساسية واحدة فقط لكل منتج |
| `product_reviews` | `uq_product_buyer_review` على `(product_id, buyer_id)` | منع تقييم المشتري لنفس المنتج أكثر من مرة |
| `reservation_orders` | `uq_reservation_orders_idempotency` على `(buyer_id, idempotency_key)` | دعم `X-Idempotency-Key` ومنع الطلبات المكررة |
| `personal_access_tokens` | `token` | تفرد التوكن في Laravel Sanctum |

---

## 4. ملاحظات التوافق مع واجهة الويب (`AgriTech_Web_API_v1.0.yaml`) وإعدادات المنصة

1. **التوافق ثنائي اللغة في `products`:** تمت إضافة `product_name_ar`, `product_name_en`, `weight`, `badge`, `is_reservable` مع الإبقاء على `product_name` لتوافق تطبيق الموبايل والسيدر.
2. **حقول الطلبات الموحدة في `reservation_orders`:** تمت إضافة `order_type` (`purchase` | `reservation`) و`notes` و`idempotency_key` المطلوبة مباشرة من `CartDrawer.jsx` و`AgriTech_Web_API_v1.0.yaml`.
3. **الحذف الناعم (`softDeletes()`):** أُضيف العمود `deleted_at` إلى `users`, `farms`, `products`, `reservation_orders`, و`disease_case_logs`. يجب إضافة `use SoftDeletes;` في Laravel Eloquent Models لهذه الجداول الخمسة حتى لا تنقطع الفواتير أو سجلات التشخيص التاريخية.
4. **ملاحظة تخزين إعدادات المنصة (`/settings` و`/admin/settings`):** للحفاظ على مخطط الـ 24 جدولاً المعتمد تماماً بدون إضافة جدول رقم 25، تُحفظ إعدادات المظهر العامة في ملف إعدادات محلي مشترك على السيرفر مثل `storage/app/platform_settings.json` (مع قراءة مؤقتة في Cache وتحديث ذري عبر `PUT /admin/settings` بقيم افتراضية مطابقة لـ `AgriTech_Web_API_v1.0.yaml`).
5. **العلاقة المنطقية المؤجلة (`fields`):** لا يوجد جدول `fields` في الـ 24 جدولاً؛ تُربط الحساسات مباشرة بـ `farms(farm_id)` في هذا الإصدار.
