import 'package:flutter/material.dart';

import '../config/app_state.dart';

part 'app_strings_catalog.dart';

/// Centralized Arabic / English localization strings for the AgriTech app.
/// Ensures consistent RTL (Arabic) and LTR (English) text across all Farmer,
/// Admin, Buyer, Auth, Settings, Modal, Service, and Error layers without
/// creating competing localization systems.
class AppStrings {
  const AppStrings(this.languageCode);

  static String activeLanguageCode = 'ar';

  static AppStrings get current => AppStrings(activeLanguageCode);

  final String languageCode;

  bool get isAr => languageCode == 'ar';

  /// Translates an application UI literal (exact or interpolated template)
  /// using the centralized catalog. Never call this on user-generated content
  /// such as farmer names, farm names, product names, descriptions, or notes.
  String tx(String arText) => isAr ? arText : _translateDynamicPattern(arText);

  /// Static convenience for non-Widget services/models/exceptions.
  static String tr(String arText) => current.tx(arText);

  TextDirection get textDirection =>
      isAr ? TextDirection.rtl : TextDirection.ltr;

  static AppStrings of(BuildContext context) {
    final appState = AppStateScope.maybeOf(context);
    if (appState != null) {
      activeLanguageCode = appState.languageCode;
      return AppStrings(appState.languageCode);
    }
    final locale = Localizations.maybeLocaleOf(context);
    final code = locale?.languageCode ?? activeLanguageCode;
    return AppStrings(code);
  }

  // --- Common / Navigation / Header ---
  String get backTooltip => isAr ? 'رجوع' : 'Back';
  String get settingsTooltip => isAr ? 'الإعدادات' : 'Settings';
  String get closeLabel => isAr ? 'إغلاق' : 'Close';
  String get cancelLabel => isAr ? 'إلغاء' : 'Cancel';
  String get understoodLabel => isAr ? 'فهمت' : 'Understood';

  String get navHome => isAr ? 'الرئيسية' : 'Home';
  String get navMonitoring => isAr ? 'المراقبة' : 'Monitoring';
  String get navDiagnosis => isAr ? 'التشخيص' : 'Diagnosis';
  String get navMyFarms => isAr ? 'مزارعي' : 'My Farms';
  String get navMyAccount => isAr ? 'حسابي' : 'My Account';
  String get navProducts => isAr ? 'المنتجات' : 'Products';
  String get navReports => isAr ? 'التقارير' : 'Reports';
  String get navDevices => isAr ? 'الأجهزة' : 'Devices';

  // --- Settings & General Settings Screens (Screens 14 & 15) ---
  String get settingsTitle => isAr ? 'الإعدادات' : 'Settings';
  String get settingsSubtitle => isAr
      ? 'خصص التطبيق حسب تفضيلاتك وتفضيلات مزرعتك'
      : 'Customize the application according to your farm preferences';

  String get generalSettingsTitle =>
      isAr ? 'الإعدادات العامة' : 'General Settings';
  String get generalSettingsSubtitle => isAr
      ? 'تخصيص اللغة ومظهر التطبيق'
      : 'Customize application language and appearance';

  String get appPreferencesSection =>
      isAr ? 'تفضيلات التطبيق' : 'Application Preferences';

  String get languageTitle => isAr ? 'اللغة' : 'Language';
  String get languageSubtitle => isAr
      ? 'لغة عرض القوائم والتقارير الزراعية'
      : 'Display language for menus and agricultural reports';
  String get arabicLabel => 'العربية';
  String get arabicBadge => isAr ? 'الافتراضية' : 'Default';
  String get englishLabel => 'English';
  String get englishBadge => isAr ? 'الإنجليزية' : 'Active';

  String get appearanceTitle => isAr ? 'المظهر' : 'Appearance';
  String get appearanceSubtitle => isAr
      ? 'اختر نمط الإضاءة المناسب لظروف الحقل'
      : 'Choose the display mode suitable for field conditions';
  String get themeLight => isAr ? 'فاتح' : 'Light';
  String get themeDark => isAr ? 'داكن' : 'Dark';
  String get themeSystem => isAr ? 'تلقائي' : 'System';

  String get notificationsSectionTitle => isAr ? 'الإشعارات' : 'Notifications';
  String get agriAlertsTitle =>
      isAr ? 'التنبيهات الزراعية' : 'Agricultural Alerts';
  String get agriAlertsDescription => isAr
      ? 'تلقي إشعارات التوصيات الذكية وفترات الري والتنبيهات المناخية العاجلة.'
      : 'Receive smart recommendation alerts, irrigation schedules, and urgent climate warnings.';

  String get syncAndConnectionTitle =>
      isAr ? 'الاتصال والمزامنة' : 'Connection & Sync';
  String get refreshAction => isAr ? 'تحديث' : 'Refresh';
  String get connectionStatusLabel =>
      isAr ? 'حالة الاتصال' : 'Connection Status';
  String get connectedToServer => isAr ? 'متصل بالخادم' : 'Connected to Server';
  String get lastFieldSyncLabel =>
      isAr ? 'آخر مزامنة ميدانية' : 'Last Field Sync';
  String syncTimeDisplay(String rawAr) {
    if (isAr) return rawAr;
    if (rawAr.contains('الآن')) return 'Just now (Updated)';
    return 'Today, 10:30 AM';
  }

  String get syncSuccessToast => isAr
      ? 'تمت مزامنة البيانات الميدانية بنجاح'
      : 'Field data synchronized successfully';

  String get helpAndSupportTitle => isAr ? 'المساعدة والدعم' : 'Help & Support';
  String get userGuideTitle => isAr ? 'دليل المستخدم' : 'User Guide';
  String get userGuideSubtitle => isAr
      ? 'تعرف على كيفية استخدام التطبيق والحساسات'
      : 'Learn how to use the app and agricultural sensors';

  String get supportTeamTitle =>
      isAr ? 'فريق الدعم والخصوصية' : 'Support & Privacy Team';
  String get supportTeamSubtitle => isAr
      ? 'أرسل مشكلة أو استفسارًا متعلقًا بالتطبيق'
      : 'Submit an issue or inquiry related to the application';

  String get aboutAppTitle => isAr ? 'حول التطبيق' : 'About the Application';
  String get appTagline =>
      isAr ? 'الزراعة الذكية والمستدامة' : 'Smart & Sustainable Agriculture';
  String get appVersionBadge => isAr ? 'v1.0.0 (تجريبي)' : 'v1.0.0 (Beta)';
  String get aboutAppDescription => isAr
      ? 'نظام زراعي ذكي متكامل مصمم لدعم المزارعين والمهندسين في إدارة المحاصيل، مراقبة الرطوبة، وتشخيص الآفات بدقة عالية.'
      : 'An integrated smart agricultural system designed to support farmers and engineers in crop management, moisture monitoring, and accurate pest diagnosis.';

  String get privacyPolicyTitle => isAr ? 'سياسة الخصوصية' : 'Privacy Policy';
  String get termsOfUseTitle => isAr ? 'شروط الاستخدام' : 'Terms of Use';
  String get appFooterText => isAr
      ? 'تطبيق AgriTech للزراعة الذكية'
      : 'AgriTech Smart Agriculture Application';

  // --- Logout Modal ---
  String get logoutTitle => isAr ? 'تسجيل الخروج' : 'Sign Out';
  String get logoutConfirmQuestion => isAr
      ? 'هل أنت متأكد من رغبتك في تسجيل الخروج من تطبيق AgriTech؟'
      : 'Are you sure you want to sign out of the AgriTech application?';
  String get logoutConfirmButton => isAr ? 'تأكيد الخروج' : 'Confirm Sign Out';

  // --- Support & Privacy Team Modal ---
  String get supportIntroText => isAr
      ? 'واجهت مشكلة أو لديك استفسار؟ اكتب التفاصيل وسنتمكن من مراجعتها.'
      : 'Facing an issue or have an inquiry? Enter the details and our team will review it.';
  String get supportRequestTypeLabel => isAr ? 'نوع الطلب' : 'Request Type';
  String get supportRequestTypePlaceholder =>
      isAr ? '[اختر نوع الطلب]' : '[Select Request Type]';

  List<(String, String)> get supportRequestTypeOptions => isAr
      ? const [
          ('account', 'مشاكل الحساب وتسجيل الدخول'),
          ('farmer_profile', 'مشاكل ملف المزارع'),
          ('sensor', 'ربط وحدة ESP32 والحساسات'),
          ('sensor_readings', 'قراءات الحساسات'),
          ('plant_diagnosis', 'تشخيص أمراض النبات'),
          ('product', 'إدارة المنتجات'),
          ('marketplace', 'السوق والطلبات'),
          ('general_inquiry', 'استفسار عام'),
          ('complaint_suggestion', 'شكوى أو اقتراح'),
        ]
      : const [
          ('account', 'Account & Login Issues'),
          ('farmer_profile', 'Farmer Profile Issues'),
          ('sensor', 'ESP32 & Sensor Connection'),
          ('sensor_readings', 'Sensor Readings'),
          ('plant_diagnosis', 'Plant Disease Diagnosis'),
          ('product', 'Product Management'),
          ('marketplace', 'Marketplace & Orders'),
          ('general_inquiry', 'General Inquiry'),
          ('complaint_suggestion', 'Complaint or Suggestion'),
        ];

  String get supportMyTicketsTitle =>
      isAr ? 'تذاكر الدعم الخاصة بي' : 'My Support Tickets';
  String get supportMyTicketsSubtitle => isAr
      ? 'متابعة حالة طلباتك وردود فريق الدعم'
      : 'Track your ticket statuses and support replies';
  String get supportViewTicketButton =>
      isAr ? 'عرض التذكرة' : 'View Ticket';
  String get supportSubmittingLabel =>
      isAr ? 'جاري إرسال الطلب...' : 'Submitting request...';
  String get supportLoginRequired => isAr
      ? 'يرجى تسجيل الدخول أولاً لإرسال تذكرة دعم ومتابعتها.'
      : 'Please sign in first to submit and track a support ticket.';
  String get supportTicketNumberLabel =>
      isAr ? 'رقم التذكرة:' : 'Ticket Number:';
  String get supportCurrentStatusLabel =>
      isAr ? 'الحالة الحالية:' : 'Current Status:';

  String get supportTitleLabel => isAr ? 'عنوان المشكلة' : 'Request Title';
  String get supportTitleHint => isAr
      ? 'اكتب عنوانًا مختصرًا للمشكلة'
      : 'Enter a brief title for the issue';
  String get supportDetailsLabel =>
      isAr ? 'تفاصيل المشكلة' : 'Detailed Description';
  String get supportDetailsHint => isAr
      ? 'اشرح المشكلة أو الاستفسار بالتفصيل...'
      : 'Describe the issue or inquiry in detail...';
  String get supportContactMethodLabel =>
      isAr ? 'طريقة التواصل المفضلة' : 'Preferred Contact Method';
  String get supportContactEmail =>
      isAr ? 'البريد الإلكتروني المسجل' : 'Registered Email Address';
  String get supportContactPhone =>
      isAr ? 'رقم الهاتف المسجل' : 'Registered Phone Number';

  String get supportPrivacyPrefix => isAr
      ? 'تُستخدم تفاصيل الطلب لمعالجة الاستفسار وفق '
      : 'Request details are used to process your inquiry according to the approved ';
  String get supportPrivacySuffix => isAr ? ' المعتمدة.' : '.';
  String get supportSubmitButton =>
      isAr ? 'إرسال إلى فريق الدعم' : 'Submit to Support Team';

  String get supportValidationAllRequired => isAr
      ? 'يرجى اختيار نوع الطلب وكتابة العنوان وتفاصيل المشكلة.'
      : 'Please select a request type and enter the title and detailed description.';
  String get supportValidationTypeRequired =>
      isAr ? 'يرجى اختيار نوع الطلب' : 'Please select a request type';
  String get supportValidationTitleRequired =>
      isAr ? 'يرجى إدخال عنوان الطلب' : 'Please enter a request title';
  String get supportValidationDetailsRequired => isAr
      ? 'يرجى كتابة تفاصيل المشكلة أو الاستفسار'
      : 'Please enter the detailed description';
  String get supportValidationContactInvalid => isAr
      ? 'يرجى التحقق من صحة وسيلة التواصل المحددة في حسابك'
      : 'Please verify that the selected contact method is valid in your account';

  String get supportLocalConfirmationBanner => isAr
      ? 'تم إرسال طلب الدعم بنجاح وسيتم مراجعته من قبل الفريق المختص.'
      : 'Support request submitted successfully and will be reviewed by our team.';

  // --- Privacy Policy Modal Sections ---
  List<(String, String)> get privacySections => isAr
      ? const [
          (
            'البيانات التي يستخدمها التطبيق',
            'قد يتعامل AgriTech مع بيانات الحساب والمزرعة وموقعها وقراءات الحساسات وصور النباتات، بحسب الميزات المستخدمة.',
          ),
          (
            'استخدام البيانات',
            'تُستخدم البيانات لدعم إدارة المزارع ومتابعة القراءات وعرض التوصيات الزراعية وتشخيص صور النباتات عند توفر الميزة.',
          ),
          (
            'التخزين والمزامنة',
            'قد تُحفظ بعض البيانات محليًا وتتم مزامنتها عند توفر الإنترنت، وفقًا للميزات المنفذة.',
          ),
          (
            'الخصوصية وحقوق المستخدم',
            'يمكن للمستخدم مراجعة بياناته وتصحيحها وطلب حذفها وفق الإجراءات التي يدعمها التطبيق.',
          ),
        ]
      : const [
          (
            'Data Used by the Application',
            'AgriTech may process account details, farm information and location, sensor readings, and plant images depending on the features used.',
          ),
          (
            'Use of Data',
            'Data is used to support farm management, monitor sensor readings, display agricultural recommendations, and diagnose plant images when available.',
          ),
          (
            'Storage and Synchronization',
            'Some data may be stored locally on the device and synchronized when an internet connection is available, according to implemented features.',
          ),
          (
            'Privacy and User Rights',
            'Users can review, update, and request deletion of their personal data in accordance with the procedures supported by the application.',
          ),
        ];

  // --- Terms of Use Modal Sections ---
  List<(String, String)> get termsSections => isAr
      ? const [
          (
            'استخدام التطبيق',
            'يساعد AgriTech على إدارة المزارع ومتابعة قراءات الحساسات وعرض التوصيات الزراعية وتشخيص صور النباتات عند توفر الميزات اللازمة.',
          ),
          (
            'متطلبات التشغيل',
            'تتطلب مراقبة القراءات حساسات متوافقة ومهيأة بصورة صحيحة، مثل DHT22 وYL-69 مع وحدة ESP32 DevKit. وقد تحتاج بعض الوظائف إلى اتصال بالإنترنت.',
          ),
          (
            'التوصيات والتشخيص',
            'تعتمد النتائج على البيانات المتاحة والقواعد الزراعية والنموذج المستخدم، وهي أدوات مساعدة لا تضمن تشخيصًا أو نتيجة زراعية مؤكدة.',
          ),
          (
            'مسؤولية المستخدم',
            'يتحمل المستخدم مسؤولية دقة البيانات المدخلة والتحقق من ظروف المزرعة قبل اتخاذ القرارات الزراعية.',
          ),
        ]
      : const [
          (
            'Application Usage',
            'AgriTech assists in managing farms, monitoring sensor readings, displaying agricultural recommendations, and diagnosing plant images when the required features are available.',
          ),
          (
            'Operating Requirements',
            'Monitoring readings requires compatible and properly configured sensors such as DHT22 and YL-69 with an ESP32 DevKit unit. Some features may require an internet connection.',
          ),
          (
            'Recommendations and Diagnosis',
            'Results depend on available data, agricultural rules, and the model used; they serve as decision-support tools and do not guarantee a definitive diagnosis or agricultural outcome.',
          ),
          (
            'User Responsibility',
            'The user is responsible for the accuracy of entered data and for verifying actual field conditions before making agricultural decisions.',
          ),
        ];

  // --- User Guide Modal Sections ---
  List<(String, String)> get userGuideSections => isAr
      ? const [
          (
            '1. البدء باستخدام التطبيق',
            'أنشئ حسابك وسجّل الدخول، ثم أضف بيانات مزرعتك وموقعها والمساحة المزروعة بالبن. استخدم الشاشة الرئيسية لمتابعة ملخص الحالة الزراعية، وانتقل إلى المراقبة للاطلاع على القراءات والتوصيات.',
          ),
          (
            '2. تركيب الحساسات وإعدادها',
            'يتولى المسؤول التقني أو فني مؤهل تركيب الحساسات وتوصيلها بوحدة ESP32 وإعدادها وربطها بالنظام واختبار وصول القراءات. لا يحتاج المزارع إلى تنفيذ التوصيلات الإلكترونية بنفسه.',
          ),
          (
            '3. الحساسات المستخدمة',
            '• DHT22: لقياس درجة حرارة الهواء والرطوبة النسبية.\n'
                '• YL-69: لتقدير رطوبة التربة.\n'
                '• ESP32 DevKit: وحدة تحكم تستقبل بيانات الحساسات وتتيح إرسالها إلى النظام وفق طريقة الاتصال المعتمدة.',
          ),
          (
            '4. متابعة القراءات',
            'اختر المزرعة المطلوبة من شاشة المراقبة، ثم اختر الحساس للاطلاع على القراءة الحالية والقراءات السابقة ومخطط تغيرها عند توفر البيانات.',
          ),
          (
            '5. عند غياب القراءات',
            'تحقق من حالة اتصال الحساس ووقت آخر قراءة. إذا استمرت المشكلة، تواصل مع المسؤول التقني لفحص الحساس وإعداد الاتصال. لا تعتبر القراءة القديمة قراءة لحظية.',
          ),
          (
            '6. التشخيص والتوصيات',
            'يمكنك إرسال صورة واضحة للنبات للتشخيص عند توفر الميزة. تعتمد التوصيات الزراعية على القراءات المتاحة والقواعد المعتمدة، وتُستخدم لمساعدة المزارع في اتخاذ القرار.',
          ),
        ]
      : const [
          (
            '1. Getting Started',
            'Create your account and sign in, then add your farm details, location, and coffee cultivation area. Use the Home screen to follow the agricultural summary and navigate to Monitoring for readings and recommendations.',
          ),
          (
            '2. Sensor Installation and Setup',
            'A technical administrator or qualified technician installs the sensors, connects them to the ESP32 unit, configures network linking, and tests data transmission. Farmers do not need to wire electronics themselves.',
          ),
          (
            '3. Supported Sensors',
            '• DHT22: Measures ambient air temperature and relative humidity.\n'
                '• YL-69: Estimates soil moisture levels.\n'
                '• ESP32 DevKit: Microcontroller unit that collects sensor data and transmits it to the system.',
          ),
          (
            '4. Monitoring Readings',
            'Select the target farm on the Monitoring screen, then choose a sensor to inspect its current reading, historical readings log, and trend chart.',
          ),
          (
            '5. When Readings Are Missing',
            'Check the sensor connection status and last reading timestamp. If the issue persists, contact technical support to inspect the sensor and connection.',
          ),
          (
            '6. Diagnosis and Recommendations',
            'Capture or select a clear coffee leaf photo for diagnosis when available. Agricultural recommendations are generated from sensor thresholds and approved rules to assist field decisions.',
          ),
        ];

  // --- Common Actions ---
  String get saveLabel => isAr ? 'حفظ' : 'Save';
  String get saveChangesLabel => isAr ? 'حفظ التعديلات' : 'Save Changes';
  String get savingLabel => isAr ? 'جاري الحفظ...' : 'Saving...';
  String get editLabel => isAr ? 'تعديل' : 'Edit';
  String get deleteLabel => isAr ? 'حذف' : 'Delete';
  String get confirmLabel => isAr ? 'تأكيد' : 'Confirm';
  String get retryLabel => isAr ? 'إعادة المحاولة' : 'Retry';
  String get loadingLabel => isAr ? 'جاري التحميل...' : 'Loading...';
  String get viewLabel => isAr ? 'عرض' : 'View';
  String get optionalLabel => isAr ? 'اختياري' : 'Optional';

  // --- Auth & Session ---
  String get loginTitle => isAr ? 'تسجيل الدخول' : 'Sign In';
  String get loginSubtitle => isAr
      ? 'سجّل دخولك لمتابعة مزرعتك'
      : 'Sign in to monitor and manage your farm';
  String get emailLabel => isAr ? 'البريد الإلكتروني' : 'Email Address';
  String get emailRequiredError =>
      isAr ? 'يرجى إدخال البريد الإلكتروني' : 'Please enter your email address';
  String get emailInvalidError => isAr
      ? 'يرجى إدخال بريد إلكتروني صحيح'
      : 'Please enter a valid email address';
  String get passwordLabel => isAr ? 'كلمة المرور' : 'Password';
  String get passwordHint => isAr ? 'أدخل كلمة المرور' : 'Enter your password';
  String get passwordShowTooltip => isAr ? 'إظهار كلمة المرور' : 'Show password';
  String get passwordRequiredError =>
      isAr ? 'يرجى إدخال كلمة المرور' : 'Please enter your password';
  String get forgotPasswordLink =>
      isAr ? 'نسيت كلمة المرور؟' : 'Forgot password?';
  String get orSignInWith => isAr ? 'أو سجّل الدخول باستخدام' : 'Or sign in with';
  String get noAccountPrompt => isAr ? 'ليس لديك حساب؟' : "Don't have an account?";
  String get createNewAccountLink =>
      isAr ? 'إنشاء حساب جديد' : 'Create an account';
  String get sessionExpiredBanner => isAr
      ? 'انتهت صلاحية الجلسة السابقة. يرجى تسجيل الدخول مرة أخرى.'
      : 'Your previous session has expired. Please sign in again.';
  String get restoreSessionErrorBanner => isAr
      ? 'تعذر الاتصال بالخادم لاستعادة الجلسة المحفوظة.'
      : 'Could not reach the server to restore your saved session.';
  String get loginGenericError => isAr
      ? 'تعذر تسجيل الدخول حالياً. يرجى المحاولة مرة أخرى.'
      : 'Unable to sign in right now. Please try again.';
  String get socialLoginGenericError => isAr
      ? 'تعذر إكمال تسجيل الدخول الاجتماعي. يرجى المحاولة مرة أخرى.'
      : 'Could not complete social sign-in. Please try again.';

  String get registerTitle => isAr ? 'إنشاء حساب جديد' : 'Create Account';
  String get registerSubtitle => isAr
      ? 'أنشئ حسابك للبدء في استخدام تطبيق AgriTech'
      : 'Create your account to start using AgriTech';
  String get accountTypeLabel => isAr ? 'نوع الحساب' : 'Account Type';
  String get roleFarmer => isAr ? 'مزارع' : 'Farmer';
  String get roleBuyer => isAr ? 'مشتري' : 'Buyer';
  String get roleAdmin => isAr ? 'مدير النظام' : 'Administrator';
  String get fullNameLabel => isAr ? 'الاسم الكامل' : 'Full Name';
  String get fullNameHint => isAr
      ? 'أدخل اسمك الكامل (الاسم الأول والأخير)'
      : 'Enter your full name (first and last)';
  String get fullNameRequiredError =>
      isAr ? 'يرجى إدخال الاسم الكامل' : 'Please enter your full name';
  String get usernameLabel => isAr ? 'اسم المستخدم' : 'Username';
  String get usernameRequiredError =>
      isAr ? 'يرجى إدخال اسم المستخدم' : 'Please enter a username';
  String get usernameSpacesError => isAr
      ? 'اسم المستخدم يجب ألا يحتوي على مسافات'
      : 'Username must not contain spaces';
  String get phoneOptionalLabel =>
      isAr ? 'رقم الهاتف (اختياري)' : 'Phone Number (Optional)';
  String get phoneLabel => isAr ? 'رقم الهاتف' : 'Phone Number';
  String get passwordMinLengthError => isAr
      ? 'كلمة المرور يجب أن تكون 8 أحرف على الأقل'
      : 'Password must be at least 8 characters';
  String get passwordPolicyHint => isAr
      ? '8 أحرف على الأقل، مع حرف كبير وحرف صغير ورقم.'
      : 'At least 8 characters with uppercase, lowercase, and a number.';
  String get confirmPasswordLabel =>
      isAr ? 'تأكيد كلمة المرور' : 'Confirm Password';
  String get confirmPasswordHint =>
      isAr ? 'أعد إدخال كلمة المرور' : 'Re-enter your password';
  String get passwordsMismatchError =>
      isAr ? 'كلمتا المرور غير متطابقتين' : 'Passwords do not match';
  String get createAccountButton => isAr ? 'إنشاء حساب' : 'Create Account';
  String get orCreateAccountWith =>
      isAr ? 'أو أنشئ حسابك باستخدام' : 'Or sign up with';
  String get alreadyHaveAccount =>
      isAr ? 'لديك حساب بالفعل؟' : 'Already have an account?';
  String get registerSuccessToast => isAr
      ? 'تم إنشاء حسابك بنجاح! مرحباً بك في AgriTech'
      : 'Account created successfully! Welcome to AgriTech';
  String get registerGenericError => isAr
      ? 'تعذر إنشاء الحساب حالياً. يرجى المحاولة مرة أخرى.'
      : 'Unable to create your account right now. Please try again.';

  // --- Email Verification ---
  String get verifyEmailTitle =>
      isAr ? 'تأكيد البريد الإلكتروني' : 'Verify Email Address';
  String get verifyEmailWaiting => isAr
      ? 'بانتظار تأكيد بريدك الإلكتروني...'
      : 'Waiting for email verification...';
  String get verifyEmailInstruction => isAr
      ? 'اضغط على رابط التأكيد داخل الرسالة، أو أدخل الرمز المكون من 6 أرقام بالأسفل.'
      : 'Tap the verification link in your email or enter the 6-digit code below.';
  String get verifyCodeFieldLabel =>
      isAr ? 'رمز التحقق (6 أرقام)' : 'Verification Code (6 digits)';
  String get verifyCodeInvalidError => isAr
      ? 'يرجى إدخال رمز التحقق المكون من 6 أرقام.'
      : 'Please enter the 6-digit verification code.';
  String get verifyNowButton => isAr ? 'تأكيد الرمز' : 'Verify Code';
  String get verifyingLabel => isAr ? 'جاري التحقق...' : 'Verifying...';
  String get resendLabel => isAr ? 'إعادة إرسال' : 'Resend';
  String resendCooldownLabel(int sec) =>
      isAr ? 'إعادة الإرسال ($secث)' : 'Resend (${sec}s)';
  String get sendingLabel => isAr ? 'جاري الإرسال...' : 'Sending...';
  String get checkNowLabel => isAr ? 'تحقق الآن' : 'Check Now';
  String get backToLoginLabel =>
      isAr ? 'العودة إلى تسجيل الدخول' : 'Back to Sign In';
  String get emailVerifiedSuccess => isAr
      ? 'تم تأكيد بريدك الإلكتروني بنجاح! مرحباً بك في AgriTech'
      : 'Email verified successfully! Welcome to AgriTech';

  // --- Privacy Policy & Terms of Use Consent Gate ---
  String get consentTitle =>
      isAr ? 'سياسة الخصوصية وشروط الاستخدام' : 'Privacy Policy & Terms of Use';
  String get consentSubtitle => isAr
      ? 'يرجى مراجعة المستندين والموافقة عليهما للمتابعة إلى لوحة المزارع'
      : 'Please review and accept both documents to continue to your farmer dashboard';
  String get consentDraftBadge => isAr
      ? 'مسودة للمراجعة قبل الإطلاق الإنتاجي — يجب اعتماد النص القانوني من مالك المشروع.'
      : 'DRAFT pending project-owner legal review before production release.';
  String get consentReadDocument => isAr ? 'قراءة المستند' : 'Read Document';
  String get consentAcceptPrivacyLabel => isAr
      ? 'لقد قرأت وأوافق على سياسة الخصوصية'
      : 'I have read and accept the Privacy Policy';
  String get consentAcceptTermsLabel => isAr
      ? 'لقد قرأت وأوافق على شروط الاستخدام'
      : 'I have read and accept the Terms of Use';
  String get consentContinueButton => isAr ? 'متابعة إلى التطبيق' : 'Continue';
  String get consentSignOutButton =>
      isAr ? 'تسجيل الخروج' : 'Sign Out';
  String get consentVersionLabel => isAr ? 'الإصدار' : 'Version';
  String get consentOfflineHint => isAr
      ? 'يتم حفظ موافقتك وإصدارها محلياً بشكل آمن للعمل دون إنترنت.'
      : 'Your acceptance and document version are saved securely on this device for offline use.';
  String get consentSaveError => isAr
      ? 'تعذر حفظ الموافقة محلياً. يرجى المحاولة مرة أخرى.'
      : 'Could not save your consent locally. Please try again.';

  // --- Yemen 22 Governorates & 333 Districts Picker ---
  String get governorateLabel => isAr ? 'المحافظة' : 'Governorate';
  String get districtLabel => isAr ? 'المديرية' : 'District';
  String get selectGovernorateTitle =>
      isAr ? 'اختر المحافظة (22)' : 'Select Governorate (22)';
  String get searchGovernorateHint => isAr
      ? 'ابحث باسم المحافظة بالعربية أو الإنجليزية...'
      : 'Search governorate in Arabic or English...';
  String get selectGovernorateHint =>
      isAr ? 'اختر المحافظة' : 'Select a governorate';
  String get selectGovernorateFirstHint =>
      isAr ? 'اختر المحافظة أولاً' : 'Select a governorate first';
  String get selectDistrictTitle =>
      isAr ? 'اختر المديرية' : 'Select District';
  String get searchDistrictHint => isAr
      ? 'ابحث باسم المديرية...'
      : 'Search district name...';
  String get selectDistrictHint => isAr ? 'اختر المديرية' : 'Select a district';
  String get noMatchingResults =>
      isAr ? 'لا توجد نتائج مطابقة' : 'No matching results';
  String get locationDatasetLoadError => isAr
      ? 'تعذر تحميل بيانات المحافظات والمديريات المحلية.'
      : 'Failed to load offline governorates and districts dataset.';
  String get legacyLocationUnmatchedHint => isAr
      ? 'تم حفظ موقع نصي سابق — يمكنك الإبقاء عليه أو اختيار محافظة رسمية من القائمة.'
      : 'Legacy location text is preserved — keep it or select an official governorate.';

  // --- Bluetooth & Location First-Time Guidance ---
  String get bleFirstTimeGuidanceTitle => isAr
      ? 'متطلبات توصيل الحساس لأول مرة'
      : 'First-Time Sensor Connection Requirements';
  String get bleFirstTimeGuidanceMessage => isAr
      ? 'لتوصيل الحساس لأول مرة، يرجى التأكد من تشغيل البلوتوث وخدمة الموقع ومنح التطبيق الأذونات المطلوبة لإتمام عملية البحث والربط.'
      : 'To connect a sensor for the first time, please enable Bluetooth and Location services and grant the required permissions to discover and pair with the device.';
  String get blePermissionRationale => isAr
      ? 'يحتاج التطبيق أذونات البحث والاتصال بالبلوتوث (والموقع على إصدارات Android 11 فأقدم) لاكتشاف وحدات ESP32 القريبة فقط. لا يتم تتبع موقعك.'
      : 'Bluetooth scan/connect permissions (and Location on Android 11 or older) are used strictly to discover nearby ESP32 boards. Your location is never tracked.';
  String get bleLocationServiceLabel =>
      isAr ? 'خدمة الموقع (GPS)' : 'Location Services';
  String get bleLocationEnabled => isAr ? 'مفعّلة' : 'Enabled';
  String get bleLocationDisabled => isAr ? 'متوقفة' : 'Disabled';
  String get bleLocationNotRequiredAndroid12 => isAr
      ? 'غير مطلوبة على Android 12+ (neverForLocation)'
      : 'Not required on Android 12+ (neverForLocation)';
  String get bleOpenBluetoothSettings =>
      isAr ? 'إعدادات البلوتوث' : 'Bluetooth Settings';
  String get bleOpenLocationSettings =>
      isAr ? 'إعدادات الموقع' : 'Location Settings';
  String get bleOpenAppSettings => isAr ? 'إعدادات التطبيق' : 'App Settings';
  String get bleGotItContinue =>
      isAr ? 'فهمت، متابعة الفحص' : 'Got it, Continue';
  String get bleLocationRequiredError => isAr
      ? 'خدمة الموقع متوقفة حالياً. يتطلب إصدار Android الحالي تشغيل الموقع لاكتشاف وحدات ESP32 عبر البلوتوث.'
      : 'Location services are disabled. This Android version requires Location to be enabled to discover ESP32 devices over Bluetooth.';
  String get bleGrantPermissionsAction =>
      isAr ? 'منح الأذونات المطلوبة' : 'Grant Required Permissions';

  // --- Farmer Main Pages Titles ---
  String get homeTitle => isAr ? 'الرئيسية' : 'Home';
  String get homeSubtitle => isAr
      ? 'إليك ملخص الحالة الزراعية اليوم'
      : "Here is today's agricultural overview";
  String get monitoringTitle =>
      isAr ? 'المراقبة الزراعية' : 'Agricultural Monitoring';
  String get monitoringSubtitle => isAr
      ? 'تابع حالة الحساسات والقراءات الحالية'
      : 'Track sensor status and latest readings';
  String get myFarmsTitle => isAr ? 'مزارعي' : 'My Farms';
  String get myFarmsSubtitle => isAr
      ? 'إدارة مزارعك وحقولك الزراعية'
      : 'Manage your farms and agricultural fields';
  String get myAccountTitle => isAr ? 'حسابي' : 'My Account';
  String get myAccountSubtitle => isAr
      ? 'إدارة بياناتك ومعلومات حسابك الزراعي'
      : 'Manage your profile and agricultural account';
  String get accountDataHeading => isAr ? 'بيانات الحساب' : 'Account Details';
  String get editProfileTitle =>
      isAr ? 'تعديل الملف الشخصي' : 'Edit Profile';
  String get emailCannotEditHelper => isAr
      ? 'لا يمكن تعديل البريد الإلكتروني'
      : 'Email address cannot be changed';
  String get profileSavedToast => isAr
      ? 'تم حفظ تعديلات الملف الشخصي بنجاح'
      : 'Profile changes saved successfully';
  String get profileSaveError => isAr
      ? 'تعذر حفظ التعديلات. يرجى المحاولة مرة أخرى.'
      : 'Could not save changes. Please try again.';
  String get phoneNotAddedYet => isAr ? 'غير مضاف بعد' : 'Not added yet';
  String get emailStatusLabel => isAr ? 'حالة البريد الإلكتروني' : 'Email Status';
  String get emailVerifiedBadge => isAr ? 'موثق' : 'Verified';
  String get emailUnverifiedBadge => isAr ? 'غير موثق' : 'Unverified';
  String get verifyActionLabel => isAr ? 'تأكيد الآن' : 'Verify Now';
  String get accountRoleLabel => isAr ? 'صفة الحساب' : 'Account Role';
  String get farmerLocationLabel => isAr ? 'موقع المزارع' : 'Farmer Location';
  String get changePasswordLabel =>
      isAr ? 'تغيير كلمة المرور' : 'Change Password';
  String get logoutAllDevicesLabel =>
      isAr ? 'خروج كل الأجهزة' : 'Sign Out All Devices';
  String get deleteAccountLabel =>
      isAr ? 'حذف الحساب نهائياً' : 'Delete Account Permanently';
  String get addFarmTitle => isAr ? 'إضافة مزرعة جديدة' : 'Add New Farm';
  String get editFarmTitle => isAr ? 'تعديل بيانات المزرعة' : 'Edit Farm';
  String get farmNameLabel => isAr ? 'اسم المزرعة' : 'Farm Name';
  String get farmDetailsAddressLabel =>
      isAr ? 'العنوان التفصيلي (اختياري)' : 'Detailed Address (Optional)';
  String get farmValidationRequired => isAr
      ? 'يرجى إدخال اسم المزرعة والمحافظة والمديرية'
      : 'Please enter the farm name, governorate, and district';
  String get farmSavedToast =>
      isAr ? 'تم حفظ المزرعة بنجاح' : 'Farm saved successfully';
  String get farmUpdatedToast => isAr
      ? 'تم تحديث بيانات المزرعة بنجاح'
      : 'Farm updated successfully';
  String get saveFarmLabel => isAr ? 'حفظ المزرعة' : 'Save Farm';
  String roleDisplayLabel(String rawRole) {
    if (isAr) return rawRole;
    switch (rawRole.trim()) {
      case 'مزارع':
      case 'farmer':
        return 'Farmer';
      case 'مشتري':
      case 'buyer':
        return 'Buyer';
      case 'مدير النظام':
      case 'admin':
        return 'Administrator';
      default:
        return rawRole;
    }
  }
}
