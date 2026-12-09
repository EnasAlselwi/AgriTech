-- ============================================================================
-- AgriTech Unified Database Schema — 24 Tables (SQLite 3.35+ / Laravel Backend)
-- ============================================================================
-- يتضمن الجداول الـ 21 الأساسية من AgriTech_Complete_Database.sql (v1.2.0)
-- مضافاً إليها:
--   1. تفعيل WAL Mode (PRAGMA journal_mode = WAL;)
--   2. حقول التوافق مع الويب (users.phone UNIQUE، حقول products ثنائية اللغة، notes و idempotency_key في الطلبات)
--   3. الحذف الناعم softDeletes() عبر عمود deleted_at في الجداول الحساسة
--   4. الجداول التكميلية الثلاثة (22..24): personal_access_tokens, jobs, sync_logs
-- ============================================================================

PRAGMA journal_mode = WAL;
PRAGMA synchronous = NORMAL;
PRAGMA foreign_keys = ON;

-- =====================================================================
-- AgriTech Complete Database
-- هذا الملف ينشئ الجداول والعلاقات والقيود والفهارس والمشغلات، ثم يضيف بيانات Seed تجريبية.
-- شغّليه على قاعدة بيانات جديدة/فارغة.
-- لتغيير البيانات لاحقًا: عدّلي قسم SEED DATA في نهاية الملف أو استبدليه ببياناتك الحقيقية.
-- البيانات الزراعية والتجارية هنا للتجربة فقط وليست بيانات إنتاج فعلية.
-- =====================================================================

-- =====================================================================
-- اسم المشروع: منصة أجري تك (AgriTech Smart Agriculture & Marketplace)
-- ملاحظات التعديل:
-- 1) حُذف دور manager لعدم وروده ضمن الأدوار المعتمدة في المخطط.
-- 2) أُنشئ disease_treatments لتمثيل علاقة المرض والعلاج من نوع M:N.
-- 3) buyers.user_id فريد لتمثيل علاقة 1:1 مع users.
-- 4) أُزيل image_url من products وأصبح product_images المصدر الموحد للصور.
-- 5) أُزيل product_id وquantity من reservation_orders؛ تفاصيل البنود في order_details.
-- 6) نوع الإشعار reservation_order مخصص لإشعار طلب الحجز.

-- الملف: schema.sql
-- تاريخ الإنشاء: 2026-10-27
-- الإصدار: 1.2.0
-- المحرك المستهدف: SQLite 3.35+
--
-- تعليمات التشغيل والربط في IntelliJ IDEA:
-- 1. من اللوحة الجانبية اليمنى: افتح نافذة Database.
-- 2. اضغط على زر (+) -> Data Source -> SQLite.
-- 3. في نافذة Data Sources and Drivers:
--    - تأكد من تحميل تعريف المشغل (Driver: SQLite xerial).
--    - في حقل File: اختر مسار إنشاء قاعدة البيانات، مثلاً:
--      charity_marketplace.db أو agritech.db
-- 4. اضغط Test Connection للتأكد من نجاح الاتصال وسلامة المشغل.
-- 5. افتح الـ Console الخاصة بقاعدة البيانات (Open Console).
-- 6. الصق محتوى هذا الملف كاملاً ونفّذه (Execute / Ctrl+Enter).
--
-- تنبيه مهم:
-- يفرض محرك SQLite إيقاف فحص المفاتيح الأجنبية افتراضياً لكل جلسة جديدة؛
-- لذا تم وضع PRAGMA foreign_keys = ON في أعلى الملف، ويجب تفعيلها
-- في كل جلسة اتصال مستقلة داخل IntelliJ IDEA.
-- =====================================================================

PRAGMA foreign_keys = ON;

-- =====================================================================
-- [1] جدول: المستخدمون (الكيان: المستخدم)
-- يحفظ بيانات الحساب المركزية للنظام.
-- تمت تسطيح الخاصية المركبة (اسم_المستخدم) إلى first_name و last_name.
-- تم ضبط الدور (الدور) متعدد القيم كقيد فحص CHECK للمستخدمين.
-- =====================================================================
CREATE TABLE users (
    user_id             INTEGER PRIMARY KEY AUTOINCREMENT,
    username            TEXT NOT NULL UNIQUE,                                               -- اسم المستخدم
    first_name          TEXT NOT NULL,                                                      -- الاسم الأول (من الخاصية المركبة)
    last_name           TEXT NOT NULL,                                                      -- الاسم الأخير (من الخاصية المركبة)
    email               TEXT NOT NULL UNIQUE COLLATE NOCASE,                                -- البريد الإلكتروني
    password_hash       TEXT NOT NULL,                                                      -- كلمة المرور المشفرة
    phone               TEXT,                                                               -- رقم الهاتف
    role                TEXT NOT NULL DEFAULT 'farmer'
                        CHECK(role IN ('admin', 'farmer', 'buyer')),                       -- الدور: مسؤول / مزارع / مشتري
    registration_date   TEXT NOT NULL DEFAULT (datetime('now')),                            -- تاريخ الإنشاء
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),                            -- طابع الإنشاء الزمني UTC
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))                             -- طابع التحديث الزمني UTC
);

-- =====================================================================
-- [2] جدول: المزارعون (الكيان: المزارع)
-- يمثل الملف الشخصي للمزارع المرتبط بحساب المستخدم بعلاقة 1:1.
-- =====================================================================
CREATE TABLE farmers (
    farmer_id           INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id             INTEGER NOT NULL UNIQUE REFERENCES users(user_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- معرف المستخدم الأب
    full_name           TEXT NOT NULL,                                                      -- الاسم الكامل للمزارع
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [3] جدول: المزارع (الكيان: المزرعة)
-- يمثل المزارع التابعة للمستخدم/المزارع.
-- تم تسطيح خاصية موقع_المزرعة المركبة إلى المحافظة (governorate) والمديرية (district).
-- =====================================================================
CREATE TABLE farms (
    farm_id             INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id             INTEGER NOT NULL REFERENCES users(user_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- المستخدم المدير للمزرعة
    farmer_id           INTEGER REFERENCES farmers(farmer_id) 
                        ON DELETE SET NULL ON UPDATE CASCADE,                               -- المزارع المالك
    farm_name           TEXT NOT NULL,                                                      -- اسم المزرعة
    governorate         TEXT NOT NULL,                                                      -- المحافظة (من موقع المزرعة المركب)
    district            TEXT NOT NULL,                                                      -- المديرية (من موقع المزرعة المركب)
    address             TEXT,                                                               -- العنوان التفصيلي
    crop_type           TEXT,                                                               -- نوع المحصول الرئيسي
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [4] جدول: أجهزة الاستشعار (الكيان: المستشعر)
-- الحساسات وأجهزة القياس الميدانية المثبتة في المزرعة.
-- =====================================================================
CREATE TABLE sensors (
    sensor_id           INTEGER PRIMARY KEY AUTOINCREMENT,
    farm_id             INTEGER NOT NULL REFERENCES farms(farm_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- المزرعة الحاضنة
    serial_number       TEXT NOT NULL UNIQUE,                                               -- الرقم التسلسلي الفريد للجهاز
    sensor_type         TEXT NOT NULL,                                                      -- نوع المستشعر (حرارة، رطوبة، إلخ)
    description         TEXT,                                                               -- وصف المستشعر
    unit_of_measure     TEXT NOT NULL,                                                      -- وحدة القياس (°C, %, ppm)
    status              TEXT NOT NULL DEFAULT 'active' 
                        CHECK(status IN ('active', 'inactive', 'maintenance', 'error')),     -- حالة الجهاز التشغيلية
    installation_date   TEXT,                                                               -- تاريخ التركيب
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [5] جدول: القواعد الزراعية (الكيان: قاعدة الزراعية)
-- معايير وعتبات قياس الظروف الزراعية المثلى والمقلقة.
-- =====================================================================
CREATE TABLE agricultural_rules (
    rule_id             INTEGER PRIMARY KEY AUTOINCREMENT,
    rule_name           TEXT NOT NULL,                                                      -- اسم القاعدة
    metric_type         TEXT NOT NULL,                                                      -- نوع القياس (رطوبة، حرارة)
    min_threshold       REAL NOT NULL,                                                      -- الحد الأدنى
    max_threshold       REAL NOT NULL,                                                      -- الحد الأعلى
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now')),
    CONSTRAINT chk_threshold_order CHECK(min_threshold <= max_threshold)
);

-- =====================================================================
-- [6] جدول: قراءات المستشعرات (الكيان: قراءة المستشعر - كيان ضعيف)
-- كيان ضعيف في المخطط (إطار مزدوج) تابع للمستشعر عبر علاقة «يُسجِّل».
-- =====================================================================
CREATE TABLE sensor_readings (
    reading_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    sensor_id           INTEGER NOT NULL REFERENCES sensors(sensor_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- المستشعر المصدر
    rule_id             INTEGER REFERENCES agricultural_rules(rule_id) 
                        ON DELETE SET NULL ON UPDATE CASCADE,                               -- القاعدة المطابقة
    temperature         REAL,                                                               -- درجة الحرارة المسجلة
    air_humidity        REAL,                                                               -- رطوبة الهواء المسجلة
    soil_humidity       REAL,                                                               -- رطوبة التربة المسجلة
    reading_timestamp   TEXT NOT NULL DEFAULT (datetime('now')),                            -- تاريخ ووقت القراءة
    sync_status         TEXT NOT NULL DEFAULT 'synced' 
                        CHECK(sync_status IN ('synced', 'pending', 'failed')),              -- حالة المزامنة السحابية
    client_event_id     TEXT UNIQUE,                                                        -- مفتاح idempotency للقراءة (Offline Sync) — UNIQUE constraint مطلوب بـ API
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [7] جدول: التوصيات الزراعية (الكيان: توصية الزراعية)
-- الإرشادات المولدة آلياً للمزارع بناءً على قراءات الحساسات والقواعد.
-- =====================================================================
CREATE TABLE agricultural_recommendations (
    recommendation_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    reading_id          INTEGER NOT NULL REFERENCES sensor_readings(reading_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- قراءة المستشعر المسببة
    rule_id             INTEGER REFERENCES agricultural_rules(rule_id) 
                        ON DELETE SET NULL ON UPDATE CASCADE,                               -- القاعدة الزراعية المرجعية
    recommendation_text TEXT NOT NULL,                                                      -- نص التوصية والإرشاد
    recommended_at      TEXT NOT NULL DEFAULT (datetime('now')),                            -- تاريخ ووقت التوصية
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [8] جدول: الأمراض والآفات الزراعية (الكيان: المرض)
-- سجل الأمراض والآفات التي تصيب المحاصيل.
-- تم تسطيح اسم_المرض المركب إلى اسم عربي (name_ar) واسم إنجليزي (name_en).
-- =====================================================================
CREATE TABLE diseases (
    disease_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    name_ar             TEXT NOT NULL,                                                      -- اسم المرض بالعربية (من الاسم المركب)
    name_en             TEXT,                                                               -- اسم المرض بالإنجليزية (من الاسم المركب)
    scientific_name     TEXT,                                                               -- الاسم العلمي للمرض
    description         TEXT,                                                               -- وصف الأعراض والأضرار
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [9] جدول: العلاجات والمبيدات (الكيان: العلاج)
-- الوسائل والمستحضرات المعتمدة لمكافحة أمراض وآفات المحاصيل.
-- =====================================================================
CREATE TABLE treatments (
    treatment_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    treatment_name      TEXT NOT NULL,
    treatment_type      TEXT NOT NULL
                        CHECK(treatment_type IN ('chemical', 'organic', 'biological', 'preventive', 'cultural')),
    reference_source    TEXT,
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [10] جدول الربط: الأمراض والعلاجات (علاقة متعدد إلى متعدد M:N)
-- يسمح بربط المرض بأكثر من علاج، وربط العلاج بأكثر من مرض.
-- المفتاح الأساسي المركب يمنع تكرار العلاقة نفسها.
-- =====================================================================
CREATE TABLE disease_treatments (
    disease_id          INTEGER NOT NULL REFERENCES diseases(disease_id)
                        ON DELETE CASCADE ON UPDATE CASCADE,
    treatment_id        INTEGER NOT NULL REFERENCES treatments(treatment_id)
                        ON DELETE CASCADE ON UPDATE CASCADE,
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    PRIMARY KEY (disease_id, treatment_id)
);


-- =====================================================================
-- [11] جدول: سجلات حالات الإصابة بالمرض (الكيان: سجل حالة المرض)
-- توثيق الفحوصات والتشخيصات الميدانية والصور المكتشفة في المزرعة.
-- =====================================================================
CREATE TABLE disease_case_logs (
    case_id             INTEGER PRIMARY KEY AUTOINCREMENT,
    farm_id             INTEGER NOT NULL REFERENCES farms(farm_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- المزرعة المصابة
    disease_id          INTEGER REFERENCES diseases(disease_id) 
                        ON DELETE RESTRICT ON UPDATE CASCADE,                               -- المرض المشخص (يقبل NULL في حال تشخيص نبات سليم Healthy)
    detected_at         TEXT NOT NULL DEFAULT (datetime('now')),                            -- تاريخ تسجيل الحالة
    confidence_score    REAL NOT NULL 
                        CHECK(confidence_score >= 0.0 AND confidence_score <= 1.0),         -- مستوى الثقة لنموذج الذكاء الاصطناعي (0 - 1)
    image_url           TEXT,                                                               -- رابط صورة الورقة المصابة
    client_event_id     TEXT UNIQUE,                                                        -- مفتاح idempotency من التطبيق (UUID) لمنع التكرار عند إعادة الإرسال
    predicted_label     TEXT,                                                               -- نص التصنيف كما أعاده نموذج TFLite (مثال: "Coffee leaf rust")
    model_version       TEXT,                                                               -- إصدار نموذج TFLite المستخدم للتدقيق والمراجعة
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [12] جدول: المنتجات والمحاصيل (الكيان: المنتج)
-- المنتجات الزراعية المعروضة للبيع أو الحجز عبر المنصة.
-- =====================================================================
CREATE TABLE products (
    product_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    farm_id             INTEGER NOT NULL REFERENCES farms(farm_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- المزرعة المنتجة
    product_name        TEXT NOT NULL,                                                      -- اسم المنتج
    description         TEXT,                                                               -- وصف المحصول وخصائصه
    price               REAL NOT NULL CHECK(price >= 0),                                    -- السعر الأساسي للوحدة
    available_quantity  INTEGER NOT NULL DEFAULT 0 CHECK(available_quantity >= 0),          -- الكمية المتوفرة بالمخزون
    published_at        TEXT NOT NULL DEFAULT (datetime('now')),                            -- تاريخ نشر المنتج
    processing_method   TEXT,                                                               -- طريقة المعالجة (مجفف، مغسول، عسلي، إلخ)
    agricultural_region TEXT,                                                               -- المنطقة الزراعية ومصدر المحصول
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [13] جدول: أصناف المنتجات (الكيان: صنف)
-- الأصناف والدرجات التفصيلية للمنتج الزراعي الواحد.
-- =====================================================================
CREATE TABLE product_categories (
    variety_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    product_id          INTEGER NOT NULL REFERENCES products(product_id)
                        ON DELETE CASCADE ON UPDATE CASCADE,
    variety_name        TEXT NOT NULL,
    variety_description TEXT,
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [14] جدول: صور المنتجات (الكيان: صور المنتج - كيان ضعيف)
-- المصدر الموحد لصور المنتج؛ is_primary يحدد الصورة الرئيسية، وبقية الصور للمعرض.
-- =====================================================================
CREATE TABLE product_images (
    image_id            INTEGER PRIMARY KEY AUTOINCREMENT,                                  -- معرف الصورة
    product_id          INTEGER NOT NULL REFERENCES products(product_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- المنتج الأب الإلزامي
    variety_id          INTEGER REFERENCES product_categories(variety_id) 
                        ON DELETE SET NULL ON UPDATE CASCADE,                               -- الصنف المرتبط (اختياري)
    image_url           TEXT NOT NULL,                                                      -- رابط الصورة التخزيني
    is_primary          INTEGER NOT NULL DEFAULT 0 CHECK(is_primary IN (0, 1)),             -- هل هي الصورة الرئيسية للمنتج (1 نعم، 0 لا)
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [15] جدول: المشترون (الكيان: المشتري)
-- العلاقة مع users هي 1:1؛ لذلك user_id فريد في جدول المشترين.
-- =====================================================================
CREATE TABLE buyers (
    buyer_id            INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id             INTEGER NOT NULL UNIQUE REFERENCES users(user_id)
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- ربط واحد إلى واحد مع المستخدم
    buyer_name          TEXT NOT NULL,                                                      -- اسم المشتري
    phone               TEXT,                                                               -- رقم الجوال للتواصل
    account_status      TEXT NOT NULL DEFAULT 'active' 
                        CHECK(account_status IN ('active', 'suspended', 'pending')),        -- حالة الحساب
    farmer_id           INTEGER REFERENCES farmers(farmer_id) 
                        ON DELETE SET NULL ON UPDATE CASCADE,                               -- المزارع المفضل (من المخطط)
    preferred_product_id INTEGER REFERENCES products(product_id) 
                        ON DELETE SET NULL ON UPDATE CASCADE,                               -- المنتج المرتبط باهتمام المشتري
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [16] جدول: الإشعارات والتنبيهات (الكيان: الاشعار)
-- الإشعارات المرسلة للمستخدمين بشأن الطلبات، التحذيرات المرضية، أو قراءات الحساسات.
-- =====================================================================
CREATE TABLE notifications (
    notification_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id             INTEGER NOT NULL REFERENCES users(user_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- المستخدم المستلم للإشعار
    title               TEXT NOT NULL,                                                      -- عنوان الإشعار
    message             TEXT NOT NULL,                                                      -- نص الإشعار
    notification_type   TEXT NOT NULL 
                        CHECK(notification_type IN ('inquiry', 'reservation_order', 'sensor_alert', 'disease_alert', 'system')), -- يتضمن إشعار طلب الحجز
    read_status         TEXT NOT NULL DEFAULT 'unread' 
                        CHECK(read_status IN ('read', 'unread')),                           -- حالة القراءة
    notification_timestamp TEXT NOT NULL DEFAULT (datetime('now')),                        -- وقت الإشعار
    reference_id        INTEGER,                                                            -- المعرف المرجعي العام للحدث
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [17] جدول: طلبات الحجز (الكيان: طلب_حجز)
-- بيانات رأس الطلب؛ المنتجات والكميات والأسعار التفصيلية محفوظة في order_details.
-- =====================================================================
CREATE TABLE reservation_orders (
    order_id            INTEGER PRIMARY KEY AUTOINCREMENT,
    buyer_id            INTEGER NOT NULL REFERENCES buyers(buyer_id)
                        ON DELETE CASCADE ON UPDATE CASCADE,
    total_price         REAL NOT NULL CHECK(total_price >= 0),
    order_date          TEXT NOT NULL DEFAULT (datetime('now')),
    order_status        TEXT NOT NULL DEFAULT 'pending'
                        CHECK(order_status IN ('pending', 'confirmed', 'completed', 'cancelled')),
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [18] جدول: تفاصيل بنود الطلب (الكيان: تفاصيل الطلب)
-- البنود المسجلة للطلب والكميات والأسعار الفردية.
-- =====================================================================
CREATE TABLE order_details (
    order_item_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    order_id            INTEGER NOT NULL REFERENCES reservation_orders(order_id)
                        ON DELETE CASCADE ON UPDATE CASCADE,
    product_id          INTEGER NOT NULL REFERENCES products(product_id)
                        ON DELETE RESTRICT ON UPDATE CASCADE,
    requested_quantity  INTEGER NOT NULL CHECK(requested_quantity > 0),
    unit_price          REAL NOT NULL CHECK(unit_price >= 0),
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [19] جدول: تقييمات المنتجات (الكيان: تقييم المنتج)
-- مراجعات وتقييمات المشترين للمنتجات الزراعية المستلمة.
-- =====================================================================
CREATE TABLE product_reviews (
    review_id           INTEGER PRIMARY KEY AUTOINCREMENT,                                  -- معرف التقييم
    product_id          INTEGER NOT NULL REFERENCES products(product_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- المنتج المقيم
    buyer_id            INTEGER NOT NULL REFERENCES buyers(buyer_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- المشتري المقيم
    user_id             INTEGER REFERENCES users(user_id) 
                        ON DELETE SET NULL ON UPDATE CASCADE,                               -- المستخدم المرتبط
    rating_stars        INTEGER NOT NULL CHECK(rating_stars BETWEEN 1 AND 5),               -- التقييم بالنجوم (1 إلى 5)
    comment             TEXT,                                                               -- تعليق ومراجعة المشتري
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now')),
    CONSTRAINT uq_product_buyer_review UNIQUE(product_id, buyer_id)
);

-- =====================================================================
-- [20] جدول: تذاكر الدعم الفني (الكيان: تذكرة_دعم_فني)
-- بلاغات المشكلات الفنية والشكاوى المرفوعة من مستخدمي المنصة.
-- =====================================================================
CREATE TABLE support_tickets (
    ticket_id           INTEGER PRIMARY KEY AUTOINCREMENT,                                  -- معرف التذكرة
    user_id             INTEGER NOT NULL REFERENCES users(user_id) 
                        ON DELETE CASCADE ON UPDATE CASCADE,                                -- المستخدم صاحب المشكلة
    issue_type          TEXT NOT NULL 
                        CHECK(issue_type IN ('technical', 'billing', 'sensor', 'farm_management', 'other')), -- تصنيف المشكلة
    issue_details       TEXT NOT NULL,                                                      -- تفاصيل المشكلة وشكواها
    ticket_status       TEXT NOT NULL DEFAULT 'open' 
                        CHECK(ticket_status IN ('open', 'in_progress', 'resolved', 'closed')), -- حالة التذكرة
    created_at          TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at          TEXT NOT NULL DEFAULT (datetime('now'))
);

-- =====================================================================
-- [21] جدول: مفاتيح مصادقة أجهزة ESP32 (device_keys)
-- يخزن HASH المفتاح لمصادقة الأجهزة عبر X-Device-Key Header.
-- المفتاح الخام يُرسَل للمشرف مرة واحدة عند الإصدار؛ لا يُخزَّن نصاً أبداً.
-- =====================================================================
CREATE TABLE device_keys (
    key_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    sensor_id       INTEGER NOT NULL REFERENCES sensors(sensor_id)
                    ON DELETE CASCADE ON UPDATE CASCADE,                                    -- الحساس المرتبط بالجهاز
    key_hash        TEXT NOT NULL UNIQUE,                                                   -- HASH(X-Device-Key) — لا يُخزَّن المفتاح الخام
    issued_at       TEXT NOT NULL DEFAULT (datetime('now')),                                -- تاريخ إصدار المفتاح
    expires_at      TEXT,                                                                   -- تاريخ انتهاء الصلاحية (NULL = لا تنتهي)
    revoked         INTEGER NOT NULL DEFAULT 0 CHECK(revoked IN (0, 1)),                   -- حالة الإلغاء (1=مُلغى، 0=فعّال)
    created_at      TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at      TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX idx_device_keys_sensor_id ON device_keys(sensor_id);
-- تم الاستغناء عن idx_device_keys_key_hash لوجود قيد UNIQUE الذي ينشئ فهرساً فريداً تلقائياً (sqlite_autoindex_device_keys_1)

CREATE TRIGGER trg_device_keys_updated_at AFTER UPDATE ON device_keys FOR EACH ROW
BEGIN
    UPDATE device_keys SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

-- =====================================================================
-- مُشغّلات التحديث التلقائي (TRIGGERS) لكل جدول
-- تحديث updated_at إلى التوقيت الحالي UTC عند أي عملية UPDATE على الصف
-- =====================================================================

CREATE TRIGGER trg_users_updated_at AFTER UPDATE ON users FOR EACH ROW
BEGIN
    UPDATE users SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_farmers_updated_at AFTER UPDATE ON farmers FOR EACH ROW
BEGIN
    UPDATE farmers SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_farms_updated_at AFTER UPDATE ON farms FOR EACH ROW
BEGIN
    UPDATE farms SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_sensors_updated_at AFTER UPDATE ON sensors FOR EACH ROW
BEGIN
    UPDATE sensors SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_agricultural_rules_updated_at AFTER UPDATE ON agricultural_rules FOR EACH ROW
BEGIN
    UPDATE agricultural_rules SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_sensor_readings_updated_at AFTER UPDATE ON sensor_readings FOR EACH ROW
BEGIN
    UPDATE sensor_readings SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_agricultural_recommendations_updated_at AFTER UPDATE ON agricultural_recommendations FOR EACH ROW
BEGIN
    UPDATE agricultural_recommendations SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_diseases_updated_at AFTER UPDATE ON diseases FOR EACH ROW
BEGIN
    UPDATE diseases SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_treatments_updated_at AFTER UPDATE ON treatments FOR EACH ROW
BEGIN
    UPDATE treatments SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;


CREATE TRIGGER trg_disease_case_logs_updated_at AFTER UPDATE ON disease_case_logs FOR EACH ROW
BEGIN
    UPDATE disease_case_logs SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_products_updated_at AFTER UPDATE ON products FOR EACH ROW
BEGIN
    UPDATE products SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_product_categories_updated_at AFTER UPDATE ON product_categories FOR EACH ROW
BEGIN
    UPDATE product_categories SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_product_images_updated_at AFTER UPDATE ON product_images FOR EACH ROW
BEGIN
    UPDATE product_images SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_buyers_updated_at AFTER UPDATE ON buyers FOR EACH ROW
BEGIN
    UPDATE buyers SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_notifications_updated_at AFTER UPDATE ON notifications FOR EACH ROW
BEGIN
    UPDATE notifications SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_reservation_orders_updated_at AFTER UPDATE ON reservation_orders FOR EACH ROW
BEGIN
    UPDATE reservation_orders SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_order_details_updated_at AFTER UPDATE ON order_details FOR EACH ROW
BEGIN
    UPDATE order_details SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_product_reviews_updated_at AFTER UPDATE ON product_reviews FOR EACH ROW
BEGIN
    UPDATE product_reviews SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

CREATE TRIGGER trg_support_tickets_updated_at AFTER UPDATE ON support_tickets FOR EACH ROW
BEGIN
    UPDATE support_tickets SET updated_at = datetime('now') WHERE rowid = NEW.rowid;
END;

-- =====================================================================
-- فهارس المفاتيح الأجنبية وأعمدة البحث السريع (INDEXES)
-- =====================================================================

-- فهارس المستخدمين والمزارعين والمزارع
-- ملاحظة: farmers.user_id مفهرس تلقائياً بواسطة قيد UNIQUE (sqlite_autoindex_farmers_1)
CREATE INDEX idx_farms_user_id ON farms(user_id);
CREATE INDEX idx_farms_farmer_id ON farms(farmer_id);

-- فهارس المستشعرات والقراءات والتوصيات
CREATE INDEX idx_sensors_farm_id ON sensors(farm_id);
CREATE INDEX idx_sensor_readings_sensor_id ON sensor_readings(sensor_id);
CREATE INDEX idx_sensor_readings_rule_id ON sensor_readings(rule_id);
CREATE INDEX idx_sensor_readings_timestamp ON sensor_readings(reading_timestamp);
CREATE INDEX idx_agri_recs_reading_id ON agricultural_recommendations(reading_id);
CREATE INDEX idx_agri_recs_rule_id ON agricultural_recommendations(rule_id);

-- فهارس الأمراض والعلاجات والتشخيصات
CREATE INDEX idx_disease_treatments_treatment_id ON disease_treatments(treatment_id);
CREATE INDEX idx_disease_case_logs_farm_id ON disease_case_logs(farm_id);
CREATE INDEX idx_disease_case_logs_disease_id ON disease_case_logs(disease_id);

-- فهارس المنتجات والأصناف والصور
CREATE INDEX idx_products_farm_id ON products(farm_id);
CREATE INDEX idx_product_categories_product_id ON product_categories(product_id);
CREATE INDEX idx_product_images_product_id ON product_images(product_id);
CREATE INDEX idx_product_images_variety_id ON product_images(variety_id);
-- يمنع تعيين أكثر من صورة رئيسية واحدة للمنتج نفسه.
CREATE UNIQUE INDEX uq_product_images_one_primary
    ON product_images(product_id) WHERE is_primary = 1;

-- فهارس المشترين
-- ملاحظة: buyers.user_id مفهرس تلقائياً بواسطة قيد UNIQUE (sqlite_autoindex_buyers_1)
CREATE INDEX idx_buyers_farmer_id ON buyers(farmer_id);
CREATE INDEX idx_buyers_product_id ON buyers(preferred_product_id);

-- فهارس الإشعارات والطلبات والتقييمات والدعم الفني
CREATE INDEX idx_notifications_user_id ON notifications(user_id);
CREATE INDEX idx_reservation_orders_buyer_id ON reservation_orders(buyer_id);
CREATE INDEX idx_order_details_order_id ON order_details(order_id);
CREATE INDEX idx_order_details_product_id ON order_details(product_id);
CREATE INDEX idx_product_reviews_product_id ON product_reviews(product_id);
CREATE INDEX idx_product_reviews_buyer_id ON product_reviews(buyer_id);
CREATE INDEX idx_product_reviews_user_id ON product_reviews(user_id);
CREATE INDEX idx_support_tickets_user_id ON support_tickets(user_id);

-- فهارس جدول مفاتيح الأجهزة (device_keys) — مُدرجة هنا للتوثيق؛ تعريفها في قسم الجدول أعلاه
-- idx_device_keys_sensor_id معرَّف مع الجدول [21]، وعمود key_hash مفهرس تلقائياً عبر قيد UNIQUE

-- فهارس client_event_id لدعم Offline Sync وidempotency
CREATE INDEX idx_sensor_readings_client_event_id
    ON sensor_readings(client_event_id)
    WHERE client_event_id IS NOT NULL;

CREATE INDEX idx_disease_case_logs_client_event_id
    ON disease_case_logs(client_event_id)
    WHERE client_event_id IS NOT NULL;

-- =====================================================================
-- التحقق النهائي من سلامة القيود والمفاتيح الأجنبية وتكامل البيانات
-- =====================================================================
PRAGMA foreign_key_check;
PRAGMA integrity_check;


-- =====================================================================
-- SEED DATA: بيانات تجريبية لتجربة قاعدة البيانات
-- =====================================================================

-- =====================================================================
-- AgriTech Demo Seed Data
-- بيانات تجريبية فقط لاختبار الجداول والعلاقات في قاعدة البيانات.
-- شغّلي schema أولاً على قاعدة فارغة، ثم شغّلي هذا الملف.
-- يمكن إعادة تشغيل هذا الملف بأمان نسبيًا لأنه يستخدم IDs ثابتة و INSERT OR IGNORE.
-- لا تستخدمي كلمات المرور الوهمية أو البيانات الزراعية هنا في الإنتاج.
-- =====================================================================
PRAGMA foreign_keys = ON;
BEGIN TRANSACTION;

-- 1) المستخدمون: مسؤول، مزارع، مشتري
INSERT OR IGNORE INTO users
(user_id, username, first_name, last_name, email, password_hash, phone, role)
VALUES
(1, 'demo_admin', 'مسؤول', 'تجريبي', 'admin.demo@agritech.local', 'DEMO_HASH_NOT_FOR_LOGIN', '000000001', 'admin'),
(2, 'demo_farmer', 'مزارع', 'تجريبي', 'farmer.demo@agritech.local', 'DEMO_HASH_NOT_FOR_LOGIN', '000000002', 'farmer'),
(3, 'demo_buyer', 'مشتري', 'تجريبي', 'buyer.demo@agritech.local', 'DEMO_HASH_NOT_FOR_LOGIN', '000000003', 'buyer');

-- 2) ملف المزارع والمزرعة
INSERT OR IGNORE INTO farmers (farmer_id, user_id, full_name)
VALUES (1, 2, 'مزارع تجريبي');

INSERT OR IGNORE INTO farms
(farm_id, user_id, farmer_id, farm_name, governorate, district, address, crop_type)
VALUES
(1, 2, 1, 'مزرعة البن التجريبية', 'إب', 'حبيش', 'موقع تجريبي غير حقيقي', 'البن اليمني');

-- 3) أجهزة الاستشعار: DHT22 و YL-69
INSERT OR IGNORE INTO sensors
(sensor_id, farm_id, serial_number, sensor_type, description, unit_of_measure, status, installation_date)
VALUES
(1, 1, 'DEMO-DHT22-001', 'DHT22', 'حساس تجريبي لحرارة الهواء ورطوبته', '°C / %', 'active', '2026-10-01'),
(2, 1, 'DEMO-YL69-001', 'YL-69', 'حساس تجريبي لرطوبة التربة', '% (قراءة تجريبية)', 'active', '2026-10-01');

-- 4) قواعد زراعية توضيحية؛ الحدود أدناه أمثلة للاختبار وليست إرشادات زراعية معتمدة.
INSERT OR IGNORE INTO agricultural_rules
(rule_id, rule_name, metric_type, min_threshold, max_threshold)
VALUES
(1, 'قاعدة تجريبية لرطوبة التربة', 'soil_humidity', 30, 70),
(2, 'قاعدة تجريبية لدرجة حرارة الهواء', 'temperature', 15, 30),
(3, 'قاعدة تجريبية لرطوبة الهواء', 'air_humidity', 40, 80);

-- 5) قراءات تجريبية. القراءة تسجل لكل حساس؛ الحقول غير المرتبطة بنوع الحساس تُترك NULL.
INSERT OR IGNORE INTO sensor_readings
(reading_id, sensor_id, rule_id, temperature, air_humidity, soil_humidity, reading_timestamp, sync_status)
VALUES
(1, 1, 2, 31.5, 58.0, NULL, '2026-10-28 08:00:00', 'synced'),
(2, 2, 1, NULL, NULL, 24.0, '2026-10-28 08:01:00', 'pending'),
(3, 1, 3, 27.0, 35.0, NULL, '2026-10-28 09:00:00', 'synced');

INSERT OR IGNORE INTO agricultural_recommendations
(recommendation_id, reading_id, rule_id, recommendation_text, recommended_at)
VALUES
(1, 2, 1, 'توصية تجريبية: افحصي رطوبة التربة وحاجة النبات إلى الري قبل اتخاذ القرار.', '2026-10-28 08:02:00'),
(2, 1, 2, 'تنبيه تجريبي: راجعي قراءة الحرارة وقارنيها بالحدود الزراعية المعتمدة من المختص.', '2026-10-28 08:03:00');

-- 6) أمراض وعلاجات تجريبية. لا تُعد أسماء العلاج أو الربط هنا توصية علاجية معتمدة.
INSERT OR IGNORE INTO diseases
(disease_id, name_ar, name_en, scientific_name, description)
VALUES
(1, 'صدأ أوراق البن', 'Coffee leaf rust', 'Hemileia vastatrix', 'سجل تجريبي لاختبار بيانات الأمراض.'),
(2, 'مرض تبقع أوراق البن', 'Coffee leaf spot', NULL, 'سجل تجريبي؛ يجب اعتماد التشخيص من مصدر زراعي موثوق.');

INSERT OR IGNORE INTO treatments
(treatment_id, treatment_name, treatment_type, reference_source)
VALUES
(1, 'إزالة الأجزاء النباتية المصابة والتخلص منها بطريقة مناسبة', 'cultural', 'بيانات تجريبية؛ يلزم اعتماد الإجراء من مرجع زراعي موثوق.'),
(2, 'مراجعة مختص زراعي لتحديد المكافحة المناسبة', 'preventive', 'بيانات تجريبية؛ ليس مبيدًا ولا وصفة علاجية.'),
(3, 'تحسين المتابعة الزراعية وتسجيل الأعراض', 'cultural', 'بيانات تجريبية لاختبار قاعدة البيانات.');

INSERT OR IGNORE INTO disease_treatments (disease_id, treatment_id)
VALUES (1, 1), (1, 2), (2, 2), (2, 3);

INSERT OR IGNORE INTO disease_case_logs
(case_id, farm_id, disease_id, detected_at, confidence_score, image_url)
VALUES
(1, 1, 1, '2026-10-28 10:00:00', 0.87, 'demo://coffee-leaf-image-001');

-- 7) منتج تجريبي وصنف وصورته الرئيسية
INSERT OR IGNORE INTO products
(product_id, farm_id, product_name, description, price, available_quantity, published_at, processing_method, agricultural_region)
VALUES
(1, 1, 'بن يمني تجريبي', 'منتج افتراضي لا يمثل عرضًا للبيع فعليًا.', 10.00, 100, '2026-10-28 10:00:00', 'مجفف', 'إب - بيانات تجريبية');

INSERT OR IGNORE INTO product_categories
(variety_id, product_id, variety_name, variety_description)
VALUES
(1, 1, 'عينة تجريبية', 'صنف لاختبار العلاقات فقط.');

INSERT OR IGNORE INTO product_images
(image_id, product_id, variety_id, image_url, is_primary)
VALUES
(1, 1, 1, 'demo://product-image-001', 1),
(2, 1, 1, 'demo://product-image-002', 0);

-- 8) المشتري والطلب وتفاصيله
INSERT OR IGNORE INTO buyers
(buyer_id, user_id, buyer_name, phone, account_status, farmer_id, preferred_product_id)
VALUES
(1, 3, 'مشتري تجريبي', '000000003', 'active', 1, 1);

INSERT OR IGNORE INTO reservation_orders
(order_id, buyer_id, total_price, order_date, order_status)
VALUES
(1, 1, 20.00, '2026-10-28 11:00:00', 'pending');

INSERT OR IGNORE INTO order_details
(order_item_id, order_id, product_id, requested_quantity, unit_price)
VALUES
(1, 1, 1, 2, 10.00);

-- 9) إشعار، تقييم، وتذكرة دعم
INSERT OR IGNORE INTO notifications
(notification_id, user_id, title, message, notification_type, read_status, notification_timestamp, reference_id)
VALUES
(1, 2, 'تنبيه تجريبي لرطوبة التربة', 'هذه رسالة تجريبية لاختبار ظهور التنبيهات في التطبيق.', 'sensor_alert', 'unread', '2026-10-28 08:02:00', 2);

INSERT OR IGNORE INTO product_reviews
(review_id, product_id, buyer_id, user_id, rating_stars, comment)
VALUES
(1, 1, 1, 3, 5, 'تقييم تجريبي لاختبار قاعدة البيانات فقط.');

INSERT OR IGNORE INTO support_tickets
(ticket_id, user_id, issue_type, issue_details, ticket_status)
VALUES
(1, 2, 'sensor', 'بلاغ تجريبي: اختبار تسجيل مشكلة في حساس التربة.', 'open');

COMMIT;

-- فحوصات بعد إدخال البيانات: يجب ألا تُرجع foreign_key_check أي صفوف،
-- ويجب أن تُرجع integrity_check القيمة ok.
PRAGMA foreign_key_check;
PRAGMA integrity_check;

-- استعلامات سريعة لمراجعة البيانات التجريبية:
SELECT user_id, username, role FROM users ORDER BY user_id;
SELECT farm_id, farm_name, crop_type FROM farms ORDER BY farm_id;
SELECT reading_id, sensor_id, temperature, air_humidity, soil_humidity, sync_status FROM sensor_readings ORDER BY reading_id;
SELECT disease_id, treatment_id FROM disease_treatments ORDER BY disease_id, treatment_id;
SELECT order_id, buyer_id, total_price, order_status FROM reservation_orders ORDER BY order_id;


-- ============================================================================
-- الجداول التكميلية لـ Laravel Backend (22 - 24)
-- ============================================================================

-- 22) personal_access_tokens (Laravel Sanctum Tokens)
CREATE TABLE IF NOT EXISTS personal_access_tokens (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    tokenable_type  TEXT    NOT NULL,
    tokenable_id    INTEGER NOT NULL,
    name            TEXT    NOT NULL,
    token           TEXT    NOT NULL UNIQUE,
    abilities       TEXT    NULL,
    last_used_at    TEXT    NULL,
    expires_at      TEXT    NULL,
    created_at      TEXT    NULL DEFAULT (CURRENT_TIMESTAMP),
    updated_at      TEXT    NULL DEFAULT (CURRENT_TIMESTAMP)
);

CREATE INDEX IF NOT EXISTS idx_pat_tokenable
    ON personal_access_tokens(tokenable_type, tokenable_id);

-- 23) jobs (Laravel Database Queue for Asynchronous Processing & Retention Tasks)
CREATE TABLE IF NOT EXISTS jobs (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    queue           TEXT    NOT NULL,
    payload         TEXT    NOT NULL,
    attempts        INTEGER NOT NULL DEFAULT 0,
    reserved_at     INTEGER NULL,
    available_at    INTEGER NOT NULL,
    created_at      INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_jobs_queue
    ON jobs(queue);

-- 24) sync_logs (Flutter Offline-First <-> Laravel Sync Audit & Tracking)
CREATE TABLE IF NOT EXISTS sync_logs (
    sync_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id         INTEGER NOT NULL,
    entity_type     TEXT    NOT NULL CHECK (entity_type IN ('sensor_reading', 'disease_diagnosis', 'reservation_order', 'mixed')),
    client_event_id TEXT    NULL,
    local_uuid      TEXT    NULL,
    direction       TEXT    NOT NULL DEFAULT 'upload' CHECK (direction IN ('upload', 'download')),
    status          TEXT    NOT NULL CHECK (status IN ('accepted', 'partial', 'duplicate', 'rejected')),
    items_total     INTEGER NOT NULL DEFAULT 1 CHECK (items_total >= 0),
    items_accepted  INTEGER NOT NULL DEFAULT 0 CHECK (items_accepted >= 0),
    items_duplicate INTEGER NOT NULL DEFAULT 0 CHECK (items_duplicate >= 0),
    items_rejected  INTEGER NOT NULL DEFAULT 0 CHECK (items_rejected >= 0),
    error_summary   TEXT    NULL,
    synced_at       TEXT    NOT NULL DEFAULT (CURRENT_TIMESTAMP),
    created_at      TEXT    NOT NULL DEFAULT (CURRENT_TIMESTAMP),
    updated_at      TEXT    NOT NULL DEFAULT (CURRENT_TIMESTAMP),
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
);

CREATE TRIGGER IF NOT EXISTS trg_sync_logs_updated_at
AFTER UPDATE ON sync_logs FOR EACH ROW
WHEN NEW.updated_at = OLD.updated_at
BEGIN
    UPDATE sync_logs SET updated_at = CURRENT_TIMESTAMP WHERE sync_id = OLD.sync_id;
END;

CREATE INDEX IF NOT EXISTS idx_sync_logs_user_id ON sync_logs(user_id);
CREATE INDEX IF NOT EXISTS idx_sync_logs_client_event_id ON sync_logs(client_event_id);
CREATE INDEX IF NOT EXISTS idx_sync_logs_local_uuid ON sync_logs(local_uuid);

-- ============================================================================
-- توسعة التوافق مع الويب والأمان (Web API v1.0 + Soft Deletes + Unique Constraints)
-- ============================================================================

-- 1. قيد التفرد لرقم الهاتف (مطلوب لتسجيل الدخول والتسجيل عبر الهاتف في React Web)
CREATE UNIQUE INDEX IF NOT EXISTS uq_users_phone
    ON users(phone) WHERE phone IS NOT NULL;

-- 2. دعم الحذف الناعم (Laravel softDeletes) على الكيانات الأساسية
ALTER TABLE users ADD COLUMN deleted_at TEXT NULL;
ALTER TABLE farms ADD COLUMN deleted_at TEXT NULL;
ALTER TABLE products ADD COLUMN deleted_at TEXT NULL;
ALTER TABLE reservation_orders ADD COLUMN deleted_at TEXT NULL;
ALTER TABLE disease_case_logs ADD COLUMN deleted_at TEXT NULL;

CREATE INDEX IF NOT EXISTS idx_users_deleted_at ON users(deleted_at);
CREATE INDEX IF NOT EXISTS idx_farms_deleted_at ON farms(deleted_at);
CREATE INDEX IF NOT EXISTS idx_products_deleted_at ON products(deleted_at);
CREATE INDEX IF NOT EXISTS idx_orders_deleted_at ON reservation_orders(deleted_at);
CREATE INDEX IF NOT EXISTS idx_diagnoses_deleted_at ON disease_case_logs(deleted_at);

-- 3. حقول واجهة المتجر ثنائية اللغة في جدول products
ALTER TABLE products ADD COLUMN product_name_ar TEXT NULL;
ALTER TABLE products ADD COLUMN product_name_en TEXT NULL;
ALTER TABLE products ADD COLUMN weight TEXT NULL;
ALTER TABLE products ADD COLUMN badge TEXT NULL;
ALTER TABLE products ADD COLUMN is_reservable INTEGER NOT NULL DEFAULT 0 CHECK (is_reservable IN (0, 1));

-- تعبئة product_name_ar تلقائياً من product_name للسجلات الموجودة
UPDATE products SET product_name_ar = product_name WHERE product_name_ar IS NULL;

-- 4. حقول الطلبات الموحدة ومنع التكرار في جدول reservation_orders
ALTER TABLE reservation_orders ADD COLUMN order_type TEXT NOT NULL DEFAULT 'purchase' CHECK (order_type IN ('purchase', 'reservation'));
ALTER TABLE reservation_orders ADD COLUMN notes TEXT NULL;
ALTER TABLE reservation_orders ADD COLUMN idempotency_key TEXT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_reservation_orders_idempotency
    ON reservation_orders(buyer_id, idempotency_key) WHERE idempotency_key IS NOT NULL;

-- 5. فحص سلامة العلاقات والتكامل بعد التوسعة
PRAGMA foreign_key_check;
PRAGMA integrity_check;
