<?php

/**
 * ملف إعدادات مشاركة الموارد عبر المصادر (CORS) لخادم AgriTech Laravel API.
 *
 * الوظيفة الأساسية: التحكم في النطاقات والواجهات المسموح لها بإرسال طلبات HTTP إلى نقاط النهاية،
 * مع السماح الصريح لبيئة التطوير المحلية الخاصة بواجهة React (Vite على المنفذ 5173).
 * المدخلات: متغير البيئة CORS_ALLOWED_ORIGINS (قائمة نطاقات مفصولة بفواصل عند الحاجة).
 * المخرجات: مصفوفة إعدادات Laravel CORS القياسية.
 */

// قراءة النطاقات المسموح بها من متغير البيئة أو اعتماد واجهة التطوير المحلية على المنفذ 5173 افتراضياً
$configuredOrigins = array_values(array_filter(array_map(
    static fn (string $origin): string => trim($origin),
    explode(',', (string) env('CORS_ALLOWED_ORIGINS', 'http://localhost:5173,http://127.0.0.1:5173')),
)));

return [

    // المسارات التي تنطبق عليها سياسات CORS (تشمل مسارات الـ API وملف CSRF لـ Sanctum وملفات التخزين)
    'paths' => ['api/*', 'sanctum/csrf-cookie', 'storage/*'],

    // السماح بجميع طرق HTTP القياسية (GET, POST, PATCH, PUT, DELETE, OPTIONS)
    'allowed_methods' => ['*'],

    // النطاقات المصرّح لها بالاتصال بالخادم الخلفي
    'allowed_origins' => $configuredOrigins,

    // أنماط التعبيرات النمطية للنطاقات الإضافية (فارغة افتراضياً لتشديد الأمان)
    'allowed_origins_patterns' => [],

    // السماح بجميع الترويسات القياسية مثل Authorization و Content-Type و Accept
    'allowed_headers' => ['*'],

    // الترويسات المكشوفة للمتصفح في الاستجابة
    'exposed_headers' => [],

    // مدة تخزين استجابة فحص OPTIONS المسبق (Preflight) بالثواني
    'max_age' => 0,

    // السماح بإرسال بيانات الاعتماد عند الحاجة عبر المتصفح
    'supports_credentials' => false,

];
