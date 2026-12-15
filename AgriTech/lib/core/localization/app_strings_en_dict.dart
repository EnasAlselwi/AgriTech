/// Complete Arabic-to-English UI translation dictionary and parameterized
/// pattern translator covering all 34 AgriTech screens (Auth, Buyer, Farmer,
/// IoT Monitoring, Diagnosis, Settings, and all 13 Admin modules).
library;

const Map<String, String> kAgriTechArToEn = {
  // === Auth & Register ===
  'تسجيل الدخول': 'Sign In',
  'سجّل دخولك لمتابعة مزرعتك': 'Sign in to manage and monitor your farm',
  'إنشاء حساب جديد': 'Create New Account',
  'إنشاء حساب': 'Create Account',
  'أنشئ حسابك للبدء في استخدام تطبيق AgriTech':
      'Create your account to start using AgriTech',
  'أو أنشئ حسابك باستخدام': 'Or sign up with',
  'استعادة كلمة المرور': 'Reset Password',
  'أدخل بريدك الإلكتروني لإرسال رابط الاستعادة':
      'Enter your email to receive a password reset link',
  'حساب المشتري': 'Buyer Account',
  'مرحباً بك في منصة AgriTech للمنتجات الزراعية':
      'Welcome to the AgriTech Agricultural Marketplace',
  'تطبيق AgriTech للزراعة الذكية': 'AgriTech Smart Agriculture Application',
  'نوع الحساب': 'Account Type',
  'مزارع': 'Farmer',
  'مشتري': 'Buyer',
  'مسؤول النظام': 'System Admin',
  'الاسم الكامل': 'Full Name',
  'أدخل اسمك الكامل (الاسم الأول والأخير)':
      'Enter your full name (first and last name)',
  'اسم المستخدم': 'Username',
  'البريد الإلكتروني': 'Email Address',
  'رقم الهاتف': 'Phone Number',
  'رقم الهاتف (اختياري)': 'Phone Number (Optional)',
  'كلمة المرور': 'Password',
  'تأكيد كلمة المرور': 'Confirm Password',
  'أدخل كلمة المرور': 'Enter your password',
  'أعد إدخال كلمة المرور': 'Re-enter your password',
  '8 أحرف على الأقل، مع حرف كبير وحرف صغير ورقم.':
      'At least 8 characters, including uppercase, lowercase, and a number.',
  'لديك حساب بالفعل؟': 'Already have an account?',
  'يرجى إدخال الاسم الكامل': 'Please enter your full name',
  'يرجى إدخال اسم المستخدم': 'Please enter a username',
  'اسم المستخدم يجب ألا يحتوي على مسافات': 'Username must not contain spaces',
  'يرجى إدخال بريد إلكتروني صحيح': 'Please enter a valid email address',
  'كلمة المرور يجب أن تكون 8 أحرف على الأقل':
      'Password must be at least 8 characters',
  'كلمتا المرور غير متطابقتين': 'Passwords do not match',
  'تم إنشاء حسابك بنجاح! مرحباً بك في AgriTech':
      'Your account was created successfully! Welcome to AgriTech',
  'تعذر إنشاء الحساب حالياً. يرجى المحاولة مرة أخرى.':
      'Unable to create account right now. Please try again.',
  'تعذر إكمال التسجيل الاجتماعي. يرجى المحاولة مرة أخرى.':
      'Unable to complete social sign-up. Please try again.',

  // === Farmer Home ===
  'الرئيسية': 'Home',
  'إليك ملخص الحالة الزراعية اليوم':
      "Here is today's agricultural status summary",
  'لوحة المزارع': 'Farmer Dashboard',
  'منصة المزارع': 'Farmer Platform',
  'ملخص الحالة الزراعية': 'Agricultural Status Summary',
  'محدّث': 'Updated',
  'محدّث تلقائيًا': 'Auto-updated',
  'محدث تلقائيًا': 'Auto-updated',
  'محدث الآن': 'Updated now',
  'المزارع': 'Farms',
  'الحساسات المتصلة': 'Connected Sensors',
  'التنبيهات النشطة': 'Active Alerts',
  'آخر القراءات': 'Latest Readings',
  'عرض جميع القراءات': 'View All Readings',
  'لا توجد قراءات حساسات مسجلة بعد.': 'No sensor readings recorded yet.',
  'التوصيات الزراعية ذات الأولوية': 'Priority Agricultural Recommendations',
  'مبنية على الحساسات': 'Sensor-Based',
  'مبنية على بيانات المزرعة': 'Farm Data-Based',
  'لا توجد توصيات زراعية نشطة حالياً':
      'No active agricultural recommendations right now',
  'لا توجد تنبيهات زراعية نشطة حالياً.': 'No active agricultural alerts right now.',
  'ستظهر التوصيات الذكية هنا فور وصول قراءات الحساسات.':
      'Smart recommendations will appear here once valid sensor readings arrive.',
  'عرض التفاصيل': 'View Details',
  'إدارة المنتجات والطلبات': 'Products & Orders Management',
  'إدارة منتجاتي وطلباتي': 'Manage My Products & Orders',
  'السوق الإلكتروني': 'Online Marketplace',
  'أضف منتجاتك واعرضها للمشترين عبر المنصة الإلكترونية، وتابع المنتجات المنشورة والحجوزات والطلبات من تطبيقك.':
      'List your coffee products for buyers on the marketplace and track published listings and reservations from your app.',
  'المنتجات\nالمنشورة': 'Published\nProducts',
  'الطلبات\nالجديدة': 'New\nRequests',
  'الحجوزات قيد\nالمتابعة': 'Pending\nReservations',
  'تظهر المنتجات المنشورة للمشترين عبر المنصة الإلكترونية.':
      'Approved products are publicly visible to buyers on the web marketplace.',
  'تنبيه': 'Alert',

  // === My Farms & Farm Fields ===
  'مزارعي': 'My Farms',
  'إدارة مزارع البن ومعلوماتها': 'Manage your coffee farms and details',
  'نظرة عامة على الرقعة الزراعية': 'Agricultural Area Overview',
  'مزارع مسجلة': 'Registered Farms',
  'هكتار بن': 'ha Coffee',
  'حساس نشط': 'Active Sensor',
  'الحساسات': 'Sensors',
  'إضافة مزرعة جديدة': 'Add New Farm',
  'تعديل بيانات المزرعة': 'Edit Farm Details',
  'أدخل بيانات المزرعة الأساسية، ثم أضف الحقول من إدارة الحقول':
      'Enter basic farm information, then add fields under Fields Management',
  'تحديث الاسم والموقع والعنوان التفصيلي للمزرعة':
      'Update farm name, location, and detailed address',
  'اسم المزرعة *': 'Farm Name *',
  'اسم المزرعة:': 'Farm Name:',
  'مثال: مزرعة مدرجات حراز العليا': 'e.g., Upper Haraz Terraces Farm',
  'المحافظة *': 'Governorate *',
  'المحافظة': 'Governorate',
  'المديرية *': 'District *',
  'المديرية': 'District',
  'اختر المحافظة': 'Select Governorate',
  'اختر المديرية': 'Select District',
  'اختر المحافظة أولاً لعرض المديريات المرتبطة بها.':
      'Select a governorate first to view its districts.',
  'لا توجد مديريات مسجلة لهذه المحافظة حالياً.':
      'No districts registered for this governorate yet.',
  'تعذر تحميل المحافظات من الخادم أو الذاكرة المحلية.':
      'Unable to load governorates from server or local cache.',
  'العنوان التفصيلي (اختياري)': 'Detailed Address (Optional)',
  'مثال: القرية / الطريق الرئيسي / المعلم القريب':
      'e.g., Village / Main Road / Nearby Landmark',
  'صورة المزرعة (اختياري - صورة واحدة فقط)':
      'Farm Photo (Optional — 1 photo only)',
  'اختر صورة واحدة للمزرعة (يتم ضغطها تلقائياً)':
      'Choose one farm photo (auto-compressed)',
  'الكاميرا': 'Camera',
  'المعرض': 'Gallery',
  'إزالة الصورة': 'Remove Photo',
  'حفظ المزرعة': 'Save Farm',
  'حفظ التعديلات': 'Save Changes',
  'إغلاق': 'Close',
  'إلغاء': 'Cancel',
  'تعديل': 'Edit',
  'حذف': 'Delete',
  'إعادة المحاولة': 'Retry',
  'تحديث': 'Refresh',
  'جاري الحفظ...': 'Saving...',
  'جاري التحديث...': 'Refreshing...',
  'يرجى إدخال اسم المزرعة واختيار المحافظة والمديرية المرتبطة بها':
      'Please enter the farm name and select its governorate and district',
  'تم حفظ المزرعة بنجاح': 'Farm saved successfully',
  'تم تحديث بيانات المزرعة بنجاح': 'Farm updated successfully',
  'تعذر حفظ المزرعة، يرجى التحقق من الاتصال والصورة.':
      'Unable to save farm. Please check your connection and image.',
  'تعذر اختيار الصورة، يرجى المحاولة مجدداً.':
      'Unable to select image. Please try again.',
  'تم تحديث إحصائيات المزارع والحساسات': 'Farm and sensor statistics updated',
  'ترتيب المزارع حسب': 'Sort Farms By',
  'المساحة': 'Area',
  'عدد الحساسات': 'Connected Sensors',
  'الموقع': 'Location',
  'من الأكبر إلى الأصغر مساحة (بالهكتار)':
      'Largest to smallest area (hectares)',
  'من الأكثر حساسات متصلة إلى الأقل': 'Most connected sensors first',
  'ترتيب أبجدي حسب منطقة المزرعة': 'Alphabetical by farm location',
  'الموقع:': 'Location:',
  'إجمالي المساحة:': 'Total Area:',
  'نوع المحصول:': 'Crop Type:',
  'عدد الحساسات المرتبطة:': 'Linked Sensors Count:',
  'الحساسات الميدانية النشطة': 'Active Field Sensors',
  'إدارة الحقول': 'Fields Management',
  'لا توجد حقول مضافة بعد. اضغط على ': 'No fields added yet. Tap ',
  ' لإضافة الحقول وتحديد المساحات والمحاصيل.':
      ' to add fields and specify areas and crops.',
  'لا توجد حقول مضافة بعد. اضغط على "إدارة الحقول" لإضافة الحقول وتحديد المساحات والمحاصيل.':
      'No fields added yet. Tap "Fields Management" to add fields, areas, and crops.',
  '● نشطة': '● Active',
  'لا توجد مزرعة محددة': 'No farm selected',
  'يرجى إضافة مزرعة أولاً.': 'Please add a farm first.',
  'عدد الحقول': 'Fields Count',
  'المساحة الإجمالية للمزرعة': 'Total Farm Area',
  'إضافة حقل جديد': 'Add New Field',
  'تعديل بيانات الحقل': 'Edit Field Details',
  'إضافة الحقل': 'Add Field',
  'المزرعة *': 'Farm *',
  'اسم الحقل *': 'Field Name *',
  'مثال: الحقل الشرقي': 'e.g., Eastern Field',
  'المحصول': 'Crop',
  'اختر المحصول': 'Select Crop',
  'غير محدد': 'Not specified',
  'الصنف (اختياري)': 'Crop Variety (Optional)',
  'اختر الصنف (اختياري)': 'Select Variety (Optional)',
  'بدون صنف محدد': 'No specific variety',
  'اختر المحصول أولاً لعرض الأصناف المرتبطة به.':
      'Select a crop first to view its varieties.',
  'لا توجد أصناف مسجلة لهذا المحصول — يمكنك الحفظ بدون اختيار صنف.':
      'No varieties registered for this crop — you can save without a variety.',
  'لا توجد محاصيل محملة من الخادم حالياً.':
      'No crops loaded from the server yet.',
  'مساحة الحقل': 'Field Area',
  'مثال: 1.5': 'e.g., 1.5',
  'هكتار': 'Hectare',
  'م²': 'm²',
  'فدان': 'Acre',
  'ملاحظات الحقل': 'Field Notes',
  'تفاصيل التربة أو شبكة الري...': 'Soil or irrigation details...',
  'يرجى إدخال اسم الحقل': 'Please enter the field name',
  'يرجى إدخال مساحة صحيحة أكبر من صفر':
      'Please enter a valid area greater than zero',
  'تعذر حفظ بيانات الحقل. يرجى المحاولة مرة أخرى.':
      'Unable to save field details. Please try again.',
  'حذف الحقل': 'Delete Field',
  'تعذر حذف الحقل (قد يكون مرتبطاً بحساسات نشطة).':
      'Unable to delete field (it may have active sensors attached).',
  'لا توجد حقول مضافة لهذه المزرعة بعد.':
      'No fields have been added to this farm yet.',

  // === My Products ===
  'إدارة منتجاتي': 'My Products',
  'إدارة محاصيل البن المعروضة وحالة اعتمادها':
      'Manage your coffee listings and approval status',
  'منتجاتي': 'My Products',
  'أضف منتجاتك وتابع المنتجات المنشورة والطلبات والحجوزات.':
      'Add your products and track published listings, requests, and reservations.',
  'إحصائيات المنتجات': 'Product Statistics',
  'إجمالي المنتجات': 'Total Products',
  'المنتجات المنشورة': 'Published Products',
  'الطلبات الجديدة': 'New Requests',
  'إضافة منتج جديد': 'Add New Product',
  'إضافة أول منتج': 'Add First Product',
  'تعديل المنتج': 'Edit Product',
  'تعديل بيانات المنتج': 'Edit Product Details',
  'أدخل تفاصيل المحصول أو المنتج لعرضه في المنصة':
      'Enter crop or product details to list it on the marketplace',
  'اسم المنتج *': 'Product Name *',
  'مثال: بن حرازي مجفف طبيعي': 'e.g., Natural Dried Harazi Coffee',
  'صنف المنتج أو نوع المحصول *': 'Product Category / Crop Type *',
  'السعر لكل وحدة *': 'Price per Unit *',
  'السعر للوحدة': 'Unit Price',
  'العملة:': 'Currency:',
  'ريال يمني (YER)': 'Yemeni Rial (YER)',
  'دولار (\$)': 'US Dollar (\$)',
  'ر.ي': 'YER',
  'الكمية المتوفرة *': 'Available Quantity *',
  'الكمية المتاحة': 'Available Quantity',
  'كجم': 'kg',
  'كيس 60 كجم': '60kg Bag',
  'طن': 'Ton',
  'صندوق': 'Box',
  'قطعة': 'Piece',
  'وصف المنتج': 'Product Description',
  'اكتب وصفاً موجزاً عن درجة الجودة والتحميص':
      'Write a brief description of quality grade and roast',
  'صورة المنتج (معرض الصور)': 'Product Photo (Gallery)',
  'اضغط لاختيار صورة من الاستوديو (PNG, JPG)':
      'Tap to select an image from gallery (PNG, JPG)',
  'نشر المنتج مباشرة': 'Submit for Publishing',
  'حفظ كمسودة': 'Save as Draft',
  'حفظ المنتج': 'Save Product',
  'تم حفظ المنتج بنجاح': 'Product saved successfully',
  'تم تحديث بيانات المنتج بنجاح': 'Product updated successfully',
  'يرجى إدخال اسم المنتج': 'Please enter the product name',
  'يرجى إدخال كمية صالحة': 'Please enter a valid quantity',
  'تفاصيل المنتج الزراعي': 'Agricultural Product Details',
  'معلومات كاملة ومفصلة عن المحصول وحالته الحالية':
      'Complete product information and moderation status',
  'حالة النشر:': 'Publication Status:',
  'تاريخ الإضافة:': 'Date Added:',
  'المزرعة الموردة': 'Source Farm',
  'الموقع الجغرافي': 'Geographic Location',
  'الحجوزات والمشتريات': 'Reservations & Inquiries',
  'قائمة طلبات الشراء والحجز الواردة من المشترين':
      'Incoming buyer reservation requests',
  'لا توجد حجوزات واردة لهذا المنتج حالياً.':
      'No reservation requests for this product yet.',
  'لا توجد منتجات مضافة حالياً': 'No products added yet',
  'ابدأ بإضافة منتجات مزرعتك من البن والمحاصيل لعرضها ومتابعة الطلبات والحجوزات الواردة عليها.':
      'Start listing your coffee products to publish them and track buyer requests.',
  'العودة إلى قائمة المنتجات': 'Back to Products List',
  'معاينة الحالة الفارغة': 'Preview Empty State',
  'عرض التفاصيل ←': 'View Details →',
  'اليوم': 'Today',
  'بن أخضر مجفف': 'Natural Green Coffee',
  'بن محمص': 'Roasted Coffee',
  'بن مختص': 'Specialty Coffee',
  'بن مطحون': 'Ground Coffee',
  'حبوب نيئة': 'Raw Beans',
  'يمني أصيل': 'Authentic Yemeni',
  'مزرعة البن الرئيسية': 'Main Coffee Farm',
  'مناخة، صنعاء، اليمن': "Manakhah, Sana'a, Yemen",
  'محصول بن يمني مختار بعناية من المدرجات الجبلية.':
      'Carefully selected Yemeni coffee harvest from mountain terraces.',

  // === Monitoring, Sensor Details & Recommendations ===
  'المراقبة الحية': 'Live Monitoring',
  'المراقبة الزراعية': 'Agricultural Monitoring',
  'تابع حالة الحساسات والقراءات الحالية':
      'Track sensor status and current field readings',
  'لا توجد مزارع مسجلة بعد': 'No farms registered yet',
  'أضف مزرعة أولاً لبدء عرض الحساسات والقراءات الحية.':
      'Add a farm first to view sensors and live readings.',
  'الانتقال إلى مزارعي': 'Go to My Farms',
  'اختر المزرعة للمراقبة': 'Select Farm to Monitor',
  'المزرعة المحددة': 'Selected Farm',
  'نشطة': 'Active',
  'ملخص المراقبة': 'Monitoring Summary',
  'إجمالي الحساسات': 'Total Sensors',
  'متصلة': 'Connected',
  'تنبيهات': 'Alerts',
  'حساسات الحقول': 'Field Sensors',
  'ربط ESP32': 'ESP32 Connect',
  'القراءات الحالية': 'Current Readings',
  'الآن': 'Now',
  'لا توجد قراءات حتى الآن': 'No readings yet',
  'لا توجد قراءات حتى الآن — سجّل حساساً واربطه بحقل للبدء.':
      'No readings yet — register a sensor and assign it to a field to begin.',
  'لا توجد قراءات حساسات مسجلة لهذه المزرعة بعد.':
      'No sensor readings recorded for this farm yet.',
  'تسجيل وتعيين حساس جديد': 'Register & Assign Sensor',
  'عرض سجل القراءات السابقة': 'View Reading History',
  'التوصيات الزراعية الذكية': 'Smart Agricultural Recommendations',
  'اطلع على الإجراءات المقترحة وجدولة الري بناءً على تحليلات الحساسات اللحظية.':
      'Review suggested field actions based on valid sensor readings and approved rules.',
  'عرض التوصيات والمهام': 'View Recommendations & Tasks',
  'يحتاج انتباه': 'Needs Attention',
  'طبيعي': 'Normal',
  'تفاصيل الحساس': 'Sensor Details',
  'لا توجد قراءات مسجلة': 'No readings recorded',
  'لا توجد قراءات حساسات متاحة بعد لهذه المزرعة.':
      'No sensor readings available for this farm yet.',
  'متابعة القراءات وتغيرها بمرور الوقت':
      'Track sensor readings and changes over time',
  'اختر الحساس لعرض تفاصيله': 'Select Sensor to Inspect',
  'الحساس المحدد': 'Selected Sensor',
  'القراءة الحالية': 'Current Reading',
  'مخطط تغير القراءات': 'Readings Trend Chart',
  '(بيانات توضيحية تجريبية)': '(Illustrative preview data)',
  '24 ساعة': '24h',
  '7 أيام': '7 Days',
  '30 يومًا': '30 Days',
  'منخفض': 'Low',
  'مرتفع': 'High',
  'سجل القراءات': 'Reading Log',
  'تصدير السجل الكامل (CSV)': 'Export Full Log (CSV)',
  'تم تجهيز ملف سجل القراءات (CSV)': 'Reading log (CSV) prepared',
  'معلومات الحساس': 'Sensor Information',
  'اسم الحساس والمعرف المكاني': 'Sensor Name & Location ID',
  'المزرعة التابعة': 'Assigned Farm',
  'نوع القياس': 'Measurement Type',
  'حالة الاتصال': 'Connection Status',
  'حساس متصل': 'Sensor Connected',
  'معدل التحديث': 'Sampling Interval',
  'وقت القراءة: 10:45 ص (اليوم)': 'Reading time: 10:45 AM (Today)',
  'التوصيات الزراعية': 'Agricultural Recommendations',
  'إجراءات مقترحة بناءً على قراءات الحساسات':
      'Suggested actions based on valid sensor readings',
  'ملخص التوصيات': 'Recommendations Summary',
  'محدثة من الحساسات': 'Updated from Sensors',
  'تتطلب إجراءً': 'Action Required',
  'قيد المتابعة': 'In Progress',
  'تمت معالجتها': 'Completed',
  'عاجلة': 'Urgent',
  'متوسطة': 'Medium',
  'منخفضة': 'Low',
  'التشخيص الزراعي:': 'Agricultural Assessment:',
  'الإجراء الموصى به:': 'Recommended Action:',
  'عرض التفاصيل والإجراء': 'View Details & Action',
  'إخفاء التفاصيل': 'Hide Details',
  'تم توثيق التنفيذ': 'Action Completed',
  'لا توجد توصيات مطابقة': 'No Matching Recommendations',
  'جميع الحقول والمحاصيل تعمل ضمن المستويات المثالية لهذه الفئة.':
      'No active recommendations were triggered for this filter based on current valid readings and approved rules.',
  'لا توجد توصيات مكتملة بعد.': 'No completed recommendations yet.',

  // === Diagnosis Pages ===
  'تشخيص مرض نباتي': 'Plant Disease Diagnosis',
  'افحص أوراق البن وتعرّف على الحالة المحتملة':
      'Inspect coffee leaves to identify potential diseases',
  'افحص أوراق البن وتعرّف على الحالة المحتملة بدقة وسرعة عبر تصوير الأعراض مباشرة في الحقل.':
      'Inspect coffee leaves quickly by capturing clear leaf symptoms directly in the field.',
  'أضف مزرعة أولاً': 'Add a Farm First',
  'يرجى إضافة مزرعة من شاشة مزارعي': 'Please add a farm from My Farms',
  'يرجى إضافة مزرعة أولاً قبل بدء الفحص.':
      'Please add a farm first before starting a diagnosis.',
  'إضافة مزرعة': 'Add Farm',
  'جاهز للفحص الميداني': 'Ready for Field Inspection',
  'الذكاء الاصطناعي الزراعي v2.4': 'Agricultural AI v2.4',
  '4 فئات مدعومة': '4 Supported Classes',
  'الأمراض والآفات التي يدعم النموذج تشخيصها:':
      'Diseases and pests supported by the model:',
  'صدأ أوراق البن': 'Coffee Leaf Rust',
  'صدأ الأوراق': 'Leaf Rust',
  'صدأ': 'Rust',
  'السيركوسبورا': 'Cercospora Leaf Spot',
  'الفوما': 'Phoma Leaf Blight',
  'حفارة الأوراق': 'Coffee Leaf Miner',
  'تبقع الأوراق': 'Leaf Spot',
  'التبقع': 'Spot',
  'سليمة': 'Healthy',
  'صورة ورقة البن': 'Coffee Leaf Image',
  'التقاط صورة': 'Capture Photo',
  'التقاط الصورة الآن': 'Capture Photo Now',
  'جارٍ الالتقاط...': 'Capturing...',
  'اختيار صورة': 'Choose Photo',
  'معرض الصور': 'Photo Gallery',
  'استبدال': 'Replace',
  'استبدال الصورة': 'Replace Photo',
  'إعادة الالتقاط': 'Retake',
  'إعادة التقاط الصورة': 'Retake Photo',
  'تأكيد الصورة': 'Confirm Photo',
  'بدء التشخيص': 'Start Diagnosis',
  'ضع ورقة البن داخل الإطار (1:1)': 'Place coffee leaf inside frame (1:1)',
  'ضع الورقة داخل\nالإطار': 'Place leaf\ninside frame',
  'وجّه الكاميرا وضع ورقة البن داخل الإطار المربع (1:1) ثم اضغط زر الالتقاط.':
      'Aim the camera, center the coffee leaf inside the 1:1 square frame, and tap Capture.',
  'تصوير ورقة البن (معاينة الكاميرا)': 'Coffee Leaf Capture (Camera Preview)',
  'معاينة الصورة الملتقطة': 'Captured Photo Preview',
  'معاينة العينة الملتقطة': 'Captured Sample Preview',
  'معاينة الصورة المختارة من المعرض': 'Selected Gallery Photo Preview',
  'تحقق من وضوح الأعراض على ورقة البن، ثم اضغط تأكيد أو إعادة الالتقاط.':
      'Verify leaf symptom clarity, then tap Confirm or Retake.',
  'تأكد من وضوح ورقة البن قبل تأكيد الصورة وإعدادها للتشخيص.':
      'Ensure the coffee leaf is clear before confirming the image.',
  'تأكد من وضوح الورقة وظهور الأعراض.':
      'Make sure the leaf and symptoms are clearly visible.',
  'الإضاءة مناسبة وتجنب الظلال الحادة.':
      'Use even lighting and avoid harsh shadows.',
  'حافظ على ثبات الكاميرا أثناء التصوير.': 'Keep the camera steady while capturing.',
  'التركيز التلقائي مفعّل على العينة.': 'Auto-focus active on sample.',
  'تركيز البؤرة: 98%': 'Focus sharpness: 98%',
  'تم التحقق من الوضوح': 'Clarity verified',
  'أبعاد 1:1 مربعة': '1:1 Square',
  '1:1 مربع (نموذج)': '1:1 Square (Model)',
  'الأصلية الكاملة': 'Full Original',
  'أبعاد العينة: 2400 × 2400 بكسل (1:1 مربعة)':
      'Sample dimensions: 2400 × 2400 px (1:1 square)',
  'مواصفات الفحص: 2400 × 2400 بكسل (1:1 مربعة)':
      'Inspection specs: 2400 × 2400 px (1:1 square)',
  'تم تحديد عينة الفحص الميداني وربطها بالمزرعة.':
      'Field inspection sample linked to the farm.',
  'تعذر تشغيل الكاميرا أو تم رفض إذن الوصول للكاميرا.':
      'Unable to open camera or camera permission was denied.',
  'تعذر فتح معرض الصور على الجهاز.': 'Unable to open photo gallery on device.',
  'فشل التقاط الصورة من الكاميرا.': 'Failed to capture photo from camera.',
  'حالة معالجة التشخيص': 'Diagnosis Processing Status',
  'حسناً، فهمت': 'OK, Understood',
  'معالجة التشخيص بالذكاء الاصطناعي غير متاحة حالياً لأنه لم يتم دمج نموذج الذكاء الاصطناعي أو الخادم بعد. تم حفظ الصورة المؤكدة وربطها بالمزرعة استعداداً لمرحلة ربط النموذج، ولن يتم عرض نتائج تشخيص آلية وهمية.':
      'AI diagnosis inference is not currently active because the TFLite model has not yet been integrated. The confirmed photo is saved locally and linked to your farm; no fabricated AI diagnosis will be shown.',
  'معاينة شاشة نتيجة التشخيص المرجعية (Stitch)':
      'Preview Reference Diagnosis Result Screen',
  'تعتمد نتيجة التشخيص على جودة الصورة وقدرات نموذج الذكاء الاصطناعي، ويُنصح دائمًا باستشارة المرشد الزراعي المعتمد في الحالات المعقدة.':
      'Diagnosis accuracy depends on photo quality and model capabilities; always consult an agricultural specialist for complex cases.',
  'نتيجة التشخيص': 'Diagnosis Result',
  'تفاصيل تحليل صورة ورقة البن وتوصيات الحالة':
      'Coffee leaf analysis details and treatment guidance',
  'الصورة التي تم تحليلها': 'Analyzed Image',
  'معاينة عالية الدقة': 'High-Res Preview',
  'اسحب للتحريك أو استخدم الإيماءات للمعاينة المجهرية':
      'Pinch or drag to inspect leaf symptoms closely',
  'تشخيص مؤكد': 'Confirmed Diagnosis',
  'نسبة الثقة': 'Confidence',
  'تفاصيل العينة المصابة': 'Affected Sample Details',
  'المزرعة: ': 'Farm: ',
  'الوقت: ': 'Time: ',
  'اليوم، 11:20 ص': 'Today, 11:20 AM',
  'اليوم 11:20 ص': 'Today 11:20 AM',
  'مستوى الخطورة': 'Severity Level',
  'متوسط إلى حاد': 'Moderate to Severe',
  'فترة الحضانة المحتملة': 'Estimated Incubation',
  '10 - 14 يوماً': '10–14 days',
  'طبيعة ووصف الحالة': 'Condition Overview',
  'فطر يصيب أوراق البن ويظهر على شكل بقع صفراء برتقالية مسحوقية على السطح السفلي للأوراق، ويؤدي إلى تساقطها وضعف المحصول. يعتبر من أخطر التحديات التي تهدد جودة حبوب القهوة وإنتاجية المصاطب الجبلية إذا لم يتم التدخل السريع.':
      'A fungal disease affecting coffee leaves, appearing as powdery yellow-orange spots on the underside of leaves and causing defoliation and yield loss if untreated.',
  'التوصيات العلاجية المعتمدة': 'Approved Treatment Guidance',
  '3 إجراءات موصى بها': '3 Recommended Actions',
  'عزل الأشجار المصابة والتقليم الصحي': 'Isolate Affected Trees & Prune',
  'إزالة الأوراق شديدة الإصابة فوراً وحرقها في مكان معزول لمنع انتشار الجراثيم بفعل الرياح والرطوبة.':
      'Remove heavily infected leaves promptly and dispose of them away from healthy trees to curb spore spread.',
  'الرش الوقائي بمبيد نحاسي معتمد': 'Approved Copper-Based Preventive Spray',
  'استخدام أوكسي كلوريد النحاس وفق المعايير والجرعات المعتمدة لمحصول البن، مع التركيز التام على السطح السفلي للأوراق.':
      'Apply approved copper oxychloride per certified coffee dosage guidelines, focusing on leaf undersides.',
  'تحسين التهوية والإضاءة': 'Improve Airflow & Sunlight',
  'تقليم الظلال الكثيفة لتقليل معدلات الرطوبة النسبية حول الشجيرات وتسهيل جفاف الندى الصباحي.':
      'Prune dense shade canopy to reduce humidity around trees and help morning dew dry faster.',
  'تنبيه الموثوقية والدقة': 'Reliability & Accuracy Notice',
  'النتيجة غير مؤكدة. يُنصح بالتقاط صورة أوضح وإعادة التشخيص عند الحاجة في حال تغيرت الإضاءة أو كانت الورقة غير مستقرة أثناء التصوير.':
      'If lighting was poor or the leaf moved during capture, retake a sharper photo and re-evaluate.',
  'تشخيص صورة أخرى': 'Diagnose Another Photo',
  'عرض سجل التشخيصات': 'View Diagnosis History',
  'سجل التشخيصات': 'Diagnosis History',
  'راجع نتائج التشخيص السابقة لمزارعك بدقة':
      'Review previous diagnosis results for your farms',
  'ملخص الفحوصات': 'Inspections Summary',
  'موسم 2024': 'Season 2024',
  'إجمالي\nالفحوصات': 'Total\nScans',
  'أحدث\nتشخيص': 'Latest\nScan',
  'معالجة\nومتابعة': 'Under\nTreatment',
  'ابحث عن تشخيص، مزرعة، أو آفة...': 'Search diagnosis, farm, or pest...',
  'الكل (12)': 'All (12)',
  'لا توجد تشخيصات مطابقة للبحث': 'No diagnoses match your search',
  'قم بالتقاط صورة لورقة شجرة البن للتعرف الفوري على الأمراض وتلقي إرشادات العلاج.':
      'Capture a coffee leaf photo to identify plant diseases and review treatment guidance.',

  // === My Account ===
  'حسابي': 'My Account',
  'إدارة بياناتك ومعلومات حسابك الزراعي':
      'Manage your profile and agricultural account details',
  'بيانات الحساب': 'Account Information',
  'صفة الحساب': 'Account Role',
  'موقع المزارع': 'Farmer Location',
  'تعديل الملف الشخصي': 'Edit Profile',
  'الإعدادات': 'Settings',
  'تسجيل الخروج': 'Sign Out',
  'لا يمكن تعديل البريد الإلكتروني': 'Email address cannot be modified',
  'تعذر تحميل قائمة المحافظات من قاعدة البيانات.':
      'Unable to load governorates from database.',
  'لا توجد مديريات مرتبطة بهذه المحافظة بعد.':
      'No districts linked to this governorate yet.',
  'تم حفظ تعديلات الملف الشخصي بنجاح': 'Profile updated successfully',
  'تعذر حفظ التعديلات. يرجى المحاولة مرة أخرى.':
      'Unable to save changes. Please try again.',

  // === Admin Dashboard & All 12 Admin Screens ===
  'لوحة التحكم': 'Admin Dashboard',
  'ملخص إدارة النظام والعمليات الزراعية':
      'System administration and agricultural operations overview',
  'ملخص إدارة النظام': 'System Administration Summary',
  'المزارعون': 'Farmers',
  'المنتجات': 'Products',
  'التشخيصات': 'Diagnoses',
  'الأجهزة': 'Devices',
  'النظام': 'System',
  'مهام المراجعة والمتابعة الفورية': 'Immediate Review & Monitoring Tasks',
  'طلبات المنتجات وحالة الحساسات الميدانية':
      'Product moderation queue and field sensor alerts',
  'بانتظار مراجعة النشر': 'Pending Publication Review',
  'بحاجة لصيانة وفحص': 'Needs Maintenance & Check',
  'أقسام إدارة النظام المتكاملة': 'Integrated System Management Modules',
  'إدارة المزارعين': 'Farmers Management',
  'إدارة المنصة والمنتجات': 'Marketplace & Products',
  'إدارة أمراض النباتات': 'Plant Diseases Management',
  'إدارة المعالجات والعلاجات': 'Treatments & Remedies',
  'إدارة المعالجات': 'Treatments Management',
  'إدارة القواعد والتوصيات الزراعية': 'Agricultural Rules & Recommendations',
  'إدارة القواعد والتوصيات': 'Rules & Recommendations',
  'إدارة المحتوى والمراجع الزراعية': 'Content & Agricultural References',
  'إدارة المحتوى والمراجع': 'Content & References',
  'سجل التشخيصات العام': 'Global Diagnosis Log',
  'إدارة الأجهزة والحساسات': 'Devices & Sensors',
  'التقارير والإحصاءات': 'Reports & Analytics',
  'التقارير والاحصاءات': 'Reports & Analytics',
  'إعدادات النظام': 'System Settings',
  'تقارير حية': 'Live Reports',
  'مراجعة المنتجات المنشورة من المزارعين واعتمادها أو إيقافها':
      'Review, approve, reject, or suspend farmer-submitted products',
  'إدارة قاعدة بيانات أمراض البن والأعراض ومستويات الخطورة':
      'Manage coffee disease catalog, symptoms, and severity levels',
  'تحديث البروتوكولات العلاجية والوقائية المعتمدة للأمراض':
      'Update approved preventive and therapeutic treatment protocols',
  'ضبط عتبات الحساسات وقواعد التوصيات الذكية التلقائية':
      'Configure sensor thresholds and automated recommendation rules',
  'ضبط عتبات الحساسات وقواعد التوصيات الزراعية التلقائية':
      'Configure sensor thresholds and automated agricultural rules',
  'إدارة الأدلة الإرشادية والمراجع العلمية والنشرات الموسمية':
      'Manage advisory guides, scientific references, and seasonal bulletins',
  'إدارة الأدلة الإرشادية والمراجع العلمية لمزارعي البن':
      'Manage advisory guides and scientific references for coffee farmers',
  'مراجعة جميع عمليات تشخيص الأمراض عبر مزارع المنصة':
      'Review all plant disease diagnoses across platform farms',
  'متابعة ومراجعة جميع عمليات تشخيص الأمراض عبر المنصة':
      'Monitor and verify all platform plant disease diagnoses',
  'متابعة المحطات ووحدات ESP32 والحساسات المربوطة بالمزارع':
      'Monitor ESP32 stations and farm-linked field sensors',
  'متابعة الأجهزة المسجلة والحساسات وربطها بالمزارع.':
      'Monitor registered ESP32 devices, sensors, and farm links.',
  'تحليل شامل لبيانات النظام وأداء المزارع والأجهزة':
      'Comprehensive analytics on system, farm, and device performance',
  'تحليل شامل لبيانات النظام وأداء المزارع والأجهزة.':
      'Comprehensive analytics on system, farm, and device performance.',
  'ضبط إعدادات نموذج التشخيص الذكي ومزامنة الأجهزة وسياسات النشر':
      'Configure AI diagnosis model, device sync, and publishing policies',
  'ضبط إعدادات المنصة، نموذج التشخيص الذكي، والمزامنة':
      'Configure platform settings, AI diagnosis model, and sync',

  // Admin Farmers
  'إجمالي المزارعين': 'Total Farmers',
  'متابعة حسابات المزارعين المسجلين ومزارعهم وحالة النشاط':
      'Manage registered farmer accounts, farms, and activation status',
  'ابحث باسم المزارع أو البريد أو المحافظة...':
      'Search by farmer name, email, or governorate...',
  'بانتظار التفعيل': 'Pending Activation',
  'رقم المزارع:': 'Farmer ID:',
  'رقم الهاتف:': 'Phone Number:',
  'المحافظة والمديرية:': 'Governorate & District:',
  'المزارع والأجهزة المربوطة:': 'Linked Farms & Devices:',
  'تاريخ التسجيل:': 'Registration Date:',
  'تفعيل الحساب': 'Activate Account',
  'إيقاف الحساب مؤقتاً': 'Suspend Account',

  // Admin Products & Details
  'مراجعة وإدارة المنتجات المنشورة من المزارعين في المنصة.':
      'Review and moderate farmer products submitted to the marketplace.',
  'ملخص المنتجات': 'Products Summary',
  'قائمة المنتجات المرسلة من المزارعين': 'Farmer-Submitted Products',
  'ابحث عن منتج أو اسم المزارع...': 'Search product or farmer name...',
  'الأحدث': 'Newest',
  'الأقدم': 'Oldest',
  'بانتظار': 'Pending',
  'معتمدة': 'Approved',
  'مرفوضة': 'Rejected',
  'لا توجد منتجات مطابقة للتصفية الحالية.':
      'No products match the current filter.',
  'تفاصيل المنتج': 'Product Details',
  'عرض كامل لبيانات المنتج وإجراءات المراجعة والنشر':
      'Full product information, moderation, and publishing actions',
  'إجراءات المنتج': 'Product Moderation Actions',
  'اعتماد المنتج': 'Approve Product',
  'رفض المنتج': 'Reject Product',
  'إيقاف النشر': 'Suspend Listing',
  'إعادة النشر': 'Restore Listing',
  'تعديل البيانات': 'Edit Details',
  'حذف المنتج': 'Delete Product',
  'معلومات النشر في المنصة': 'Marketplace Publication Info',
  'تفاصيل المزرعة': 'Farm Details',
  'المزارع:': 'Farmer:',
  'المزرعة:': 'Farm:',
  'المساحة:': 'Area:',
  'نوع الزراعة:': 'Crop Type:',
  'السعر:': 'Price:',
  'السعر': 'Price',
  'الفئة:': 'Category:',
  'الفئة': 'Category',
  'الكمية:': 'Quantity:',
  'اسم المنتج': 'Product Name',
  'الوصف التفصيلي': 'Detailed Description',
  'تاريخ النشر:': 'Published At:',
  'حالة الظهور:': 'Visibility:',
  'عدد المشاهدات:': 'Views:',
  '● ظاهر في المنصة': '● Visible on Marketplace',
  '● مخفي من المنصة': '● Hidden from Marketplace',
  '● مفعل': '● Active',
  '● موقوف': '● Suspended',
  'بن يمني': 'Yemeni Coffee',
  'أسمدة عضوية': 'Organic Fertilizers',
  'شتلات زراعية': 'Seedlings',
  'مبيدات طبيعية': 'Natural Pesticides',
  'معدات زراعية': 'Agricultural Tools',
  'تأكيد الإجراء': 'Confirm Action',
  'تأكيد إيقاف النشر': 'Confirm Suspension',
  'تأكيد إعادة تفعيل النشر': 'Confirm Restoration',
  'تأكيد الحذف': 'Confirm Deletion',
  'تأكيد حذف المنتج': 'Confirm Product Deletion',
  'سيتم إخفاء هذا المنتج مؤقتاً من سوق المنصة ولن يتمكن الزبائن من رؤيته حتى تتم إعادة تفعيله.':
      'This product will be temporarily hidden from the public marketplace until restored.',
  'سيصبح هذا المنتج ظاهراً لجميع الزوار والمزارعين على المنصة فوراً.':
      'This product will immediately become publicly visible on the marketplace.',
  'هل أنت متأكد من رغبتك في حذف هذا المنتج نهائياً من المنصة وقاعدة البيانات؟':
      'Are you sure you want to permanently delete this product?',
  'تم اعتماد المنتج ونشره على المنصة بنجاح':
      'Product approved and published successfully',
  'تم رفض المنتج': 'Product rejected',
  'تم إيقاف نشر المنتج بنجاح': 'Product suspended successfully',
  'تمت إعادة تفعيل ونشر المنتج بنجاح': 'Product restored and published',
  'تم حفظ تعديلات المنتج بنجاح': 'Product changes saved successfully',

  // Admin Diseases
  'إدارة قاعدة بيانات أمراض البن والأعراض ومؤشرات التشخيص':
      'Manage coffee diseases, symptoms, and diagnostic indicators',
  'إضافة مرض نباتي جديد': 'Add New Plant Disease',
  'ابحث باسم المرض أو الاسم العلمي...':
      'Search by disease name or scientific name...',
  'اسم المرض (بالعربية)': 'Disease Name (Arabic)',
  'الاسم العلمي': 'Scientific Name',
  'الأعراض والمؤشرات الحقلية': 'Field Symptoms & Indicators',
  'اكتب وصف الأعراض المميزة على الأوراق...':
      'Describe distinguishing leaf symptoms...',
  'مثال: عفن الجذور الفيوزاريومي': 'e.g., Fusarium Root Rot',
  'حفظ المرض': 'Save Disease',
  'يرجى إدخال اسم المرض': 'Please enter the disease name',
  'تمت إضافة المرض النباتي إلى قاعدة البيانات بنجاح':
      'Plant disease added to database successfully',
  'تأكيد حذف المرض': 'Confirm Disease Deletion',
  'فطري': 'Fungal',
  'حشري': 'Insect / Pest',
  'نقص عناصر': 'Nutrient Deficiency',
  'عالي الخطورة': 'High Risk',
  'متوسط': 'Moderate',
  '7 - 12 يوماً': '7–12 days',
  'أعراض مرضية مسجلة في قاعدة بيانات التشخيص.':
      'Recorded symptom profile in the diagnosis catalog.',

  // Admin Treatments
  'إدارة البروتوكولات العلاجية والوقائية المعتمدة لأمراض النباتات':
      'Manage approved preventive and treatment protocols',
  'إضافة معالجة جديدة': 'Add New Treatment',
  'إضافة بروتوكول معالجة جديد': 'Add New Treatment Protocol',
  'ابحث باسم المعالجة أو المرض المستهدف...':
      'Search by treatment or target disease...',
  'عنوان المعالجة': 'Treatment Title',
  'مثال: رش مستخلص الثوم والنيم الوقائي': 'e.g., Preventive Neem Extract Spray',
  'الجرعة الموصى بها': 'Recommended Dosage',
  'مثال: 3 مل لكل لتر ماء': 'e.g., 3 ml per liter of water',
  'طريقة التطبيق الميداني': 'Field Application Method',
  'اشرح خطوات الرش أو الإضافة مع الري...':
      'Explain spray or soil application steps...',
  'حفظ المعالجة': 'Save Treatment',
  'يرجى إدخال عنوان المعالجة': 'Please enter the treatment title',
  'تمت إضافة بروتوكول المعالجة بنجاح': 'Treatment protocol added successfully',
  'تأكيد حذف المعالجة': 'Confirm Treatment Deletion',
  'عضوي / حيوي': 'Organic / Biological',
  'كيميائي مرخص': 'Licensed Chemical',
  'وقائي': 'Preventive',
  '2.5 جم / لتر ماء': '2.5 g / L water',
  '7 أيام قبل الحصاد': '7 days pre-harvest',
  'تطبيق ورقي منتظم وفق إرشادات المهندس الزراعي.':
      'Regular foliar application per agronomist guidance.',

  // Admin Rules
  'إضافة قاعدة زراعية جديدة': 'Add New Agricultural Rule',
  'إضافة قاعدة وتوصية زراعية': 'Add Agricultural Rule & Recommendation',
  'ابحث برمز القاعدة أو عنوانها أو نوع الحساس...':
      'Search by rule code, title, or sensor metric...',
  'عنوان القاعدة الزراعية': 'Rule Title',
  'مثال: قاعدة ري المدرجات عند انخفاض الرطوبة':
      'e.g., High Temperature Stress Alert',
  'الحد الأدنى': 'Min Threshold',
  'الحد الأعلى': 'Max Threshold',
  'نص التوصية التلقائية للمزارع': 'Automated Farmer Recommendation Text',
  'اكتب الإجراء الزراعي المقترح...': 'Enter recommended agricultural action...',
  'حفظ القاعدة': 'Save Rule',
  'يرجى إدخال عنوان القاعدة': 'Please enter the rule title',
  'تمت إضافة القاعدة الزراعية وتفعيلها بنجاح':
      'Agricultural rule added and enabled successfully',
  'الري والرطوبة': 'Irrigation & Moisture',
  'المناخ والحرارة': 'Climate & Temperature',
  'التسميد والوقاية': 'Fertilization & Protection',
  'وقائية': 'Preventive',
  'رطوبة التربة (YL-69)': 'Soil Moisture (YL-69 — Calibrated Only)',
  'تطبيق الإجراء الزراعي الموصى به وفق قراءة الحساس.':
      'Apply the recommended agricultural action based on valid sensor data.',

  // Admin Content
  'إضافة مرجع أو محتوى إرشادي': 'Add Guide or Scientific Reference',
  'ابحث بعنوان الدليل أو جهة الإصدار...': 'Search by guide title or publisher...',
  'عنوان المرجع أو الدليل': 'Reference or Guide Title',
  'الجهة المصدرة / المؤلف': 'Publisher / Author',
  'ملخص المحتوى الإرشادي': 'Advisory Content Summary',
  'نشر المرجع': 'Publish Reference',
  'يرجى إدخال عنوان المرجع': 'Please enter the reference title',
  'تم نشر المرجع الزراعي بنجاح': 'Agricultural reference published successfully',
  'دليل زراعي': 'Agricultural Guide',
  'مرجع علمي': 'Scientific Reference',
  'نشرة موسمية': 'Seasonal Bulletin',
  'منشور (إيقاف)': 'Published (Unpublish)',
  'مسودة (نشر)': 'Draft (Publish)',
  'وحدة الإرشاد الزراعي - AgriTech': 'AgriTech Agricultural Extension Unit',
  'محتوى إرشادي معتمد لمزارعي البن اليمني.':
      'Approved advisory content for Yemeni coffee farmers.',

  // Admin Diagnosis History
  'إجمالي التشخيصات': 'Total Diagnoses',
  'إصابة مؤكدة': 'Confirmed Infection',
  'سليم': 'Healthy',
  'ابحث برقم التشخيص أو المرض أو اسم المزرعة...':
      'Search by diagnosis code, disease, or farm...',
  'مراجعة': 'Review',
  'معتمد ✓': 'Verified ✓',
  'ملاحظة المهندس / مسؤول النظام للمزارع': 'Agronomist / Admin Note for Farmer',
  'أضف توجيهات فنية للمزارع...': 'Add technical guidance for the farmer...',
  'اعتماد التشخيص وحفظ الملاحظة': 'Verify Diagnosis & Save Note',

  // Admin Devices
  'ملخص الأجهزة': 'Devices Summary',
  'إجمالي الأجهزة': 'Total Devices',
  'إضافة جهاز جديد': 'Add New Device',
  'تسجيل جهاز أو حساس جديد': 'Register New Device or Sensor',
  'ابحث برقم الجهاز أو اسمه أو اسم المزرعة...':
      'Search by device ID, name, or farm...',
  'تصفية': 'Filter',
  'متصل فقط': 'Connected Only',
  'بحاجة لصيانة': 'Needs Maintenance',
  'غير متصلة': 'Disconnected',
  'لا توجد أجهزة مطابقة لبحثك الحالي.': 'No devices match your current search.',
  'اسم الجهاز / المستشعر': 'Device / Sensor Name',
  'مثال: محطة مراقبة الطقس 3': 'e.g., Weather Station 3',
  'الرقم التعريفي الفريد (MAC / Serial ID)': 'Unique Hardware ID (MAC / Serial)',
  'نوع الجهاز': 'Device Type',
  'الربط بالمزرعة': 'Assign to Farm',
  'وحدة تحكم رئيسية (Gateway/ESP32)': 'ESP32 Controller Board (Gateway)',
  'مستشعر رطوبة التربة (Soil Sensor)': 'Soil Moisture Sensor (YL-69 Raw ADC)',
  'مستشعر حرارة ومناخ (Climate DHT)': 'Climate Sensor (DHT22)',
  'محطة تجميع بيانات متعددة': 'Multi-Sensor Data Station',
  'حفظ الجهاز': 'Save Device',
  'يرجى إدخال اسم الجهاز أو الحساس': 'Please enter the device or sensor name',
  'المعرف البرمجي:': 'Device Code:',
  'المزرعة الملحقة:': 'Linked Farm:',
  'الوصف التقني:': 'Technical Description:',
  'تاريخ آخر تزامن:': 'Last Check-in:',
  'مستوى البطارية / الطاقة:': 'Power / Battery Level:',
  'إعادة تشغيل الجهاز': 'Restart Device',
  'معايرة القياسات': 'Calibrate Measurements',

  // Admin Reports
  'لوحة الإحصاءات': 'Analytics Overview',
  'التقارير التفصيلية': 'Detailed Reports',
  'ملخص عام': 'General Summary',
  'آخر 7 أيام': 'Last 7 Days',
  'آخر 30 يوم': 'Last 30 Days',
  'آخر 90 يوم': 'Last 90 Days',
  'مزارع مسجل': 'Registered Farmers',
  'مزرعة نشطة': 'Active Farms',
  'منتج منشور': 'Published Products',
  'تشخيص': 'Diagnoses',
  'جهاز': 'Devices',
  'منتج': 'Products',
  'متوسط قراءات البيئة': 'Average Environmental Readings',
  'الحرارة (°C)': 'Temperature (°C)',
  'الرطوبة (%)': 'Humidity (%)',
  'رطوبة التربة (%)': 'Soil Moisture (Calibrated %)',
  'حالة الأجهزة': 'Devices Status',
  'تصنيف التشخيصات': 'Diagnosis Classification',
  'أعلى الأمراض شيوعًا': 'Most Frequent Diseases',
  'توزيع المنتجات حسب الفئة': 'Products by Category',
  'لا توجد إصابات مسجلة بعد': 'No infections recorded yet',
  'لا توجد منتجات (0)': 'No products (0)',
  'أخرى': 'Other',
  'إنشاء تقرير مخصص': 'Create Custom Report',
  'تصدير التقرير': 'Export Report',
  'جاري تصدير التقرير بصيغة PDF...': 'Exporting report as PDF...',
  'اسم التقرير': 'Report Name',
  'مثال: تقرير أداء المزارع الشهري': 'e.g., Monthly Farm Performance Report',
  'نطاق البيانات': 'Data Scope',
  'جميع المزارع والأجهزة': 'All Farms & Devices',
  'قراءات البيئة فقط': 'Environmental Readings Only',
  'تصنيف التشخيصات فقط': 'Diagnosis Breakdown Only',
  'إنشاء الآن': 'Create Now',
  'يرجى إدخال اسم التقرير': 'Please enter a report name',
  'تم إنشاء التقرير المخصص بنجاح': 'Custom report created successfully',

  // Admin System Settings & Account
  'إعدادات نموذج التشخيص الذكي (AI)': 'AI Diagnosis Model Settings',
  'إصدار النموذج النشط:': 'Active Model Version:',
  'الحد الأدنى لنسبة الثقة المعتمدة:': 'Minimum Accepted Confidence:',
  'تحويل التشخيصات منخفضة الثقة للمراجعة البشرية':
      'Route low-confidence diagnoses for human review',
  'إعدادات مزامنة الأجهزة والحساسات': 'Device & Sensor Sync Settings',
  'فترة تحديث قراءات ESP32:': 'ESP32 Reading Interval:',
  'تنبيه انقطاع الاتصال بعد:': 'Offline Alert Threshold:',
  'سياسات مراجعة ونشر المنتجات': 'Product Moderation & Publishing Policies',
  'اشتراط موافقة الإدارة قبل نشر منتجات المزارعين':
      'Require admin approval before publishing farmer products',
  'إشعار المزارع تلقائياً عند اعتماد أو رفض المنتج':
      'Automatically notify farmer when product is approved or rejected',
  'حفظ إعدادات النظام': 'Save System Settings',
  'تم حفظ إعدادات النظام وتعميم السياسات بنجاح':
      'System settings saved successfully',
  'إدارة الحساب الشخصي وصلاحيات مسؤول النظام':
      'Manage administrator profile and system permissions',
  'المقر الإداري': 'Administrative Office',
  'تعديل بيانات مسؤول النظام': 'Edit Administrator Profile',
  'رقم الهاتف الرسمي': 'Official Phone Number',
  'صفة الحساب (غير قابلة للتعديل الذاتي)': 'Account Role (Read-Only)',
  'تم حفظ بيانات حساب مسؤول النظام بنجاح':
      'Administrator profile saved successfully',

  // Common Statuses & Shared Badges
  'الكل': 'All',
  'منشور': 'Published',
  'معتمد': 'Approved',
  'بانتظار المراجعة': 'Pending Review',
  'مسودة': 'Draft',
  'مرفوض': 'Rejected',
  'موقوف': 'Suspended',
  'نشط': 'Active',
  'مكتمل': 'Complete',
  'غير مكتمل': 'Incomplete',
  'متصل': 'Connected',
  'غير متصل': 'Disconnected',
  'موثق': 'Verified',
  'وصول غير مصرح': 'Unauthorized Access',
  'التحكم بالصلاحيات والأدوار في النظام':
      'Role-Based Access Control in AgriTech',
  'غير مصرح بالوصول إلى هذه الواجهة':
      'You are not authorized to access this screen',
  'العودة إلى لوحة التحكم': 'Return to Admin Dashboard',
  'العودة إلى حساب المشتري': 'Return to Buyer Account',
  'العودة إلى الرئيسية للمزارع': 'Return to Farmer Home',
  'صفة الحساب: مشتري': 'Account Role: Buyer',
  'بيانات الحساب الموثقة': 'Verified Account Details',
  'غير مضاف بعد': 'Not added yet',
};

/// Translates dynamic parameterized Arabic UI strings into natural English.
String translateAgriTechPatternEn(
  String text,
  String Function(String) tr,
) {
  final t = text.trim();

  // Field / farm / device counts & parenthesized headers
  final parenMatch = RegExp(r'^(.+?)\s*\(([^)]+)\)$').firstMatch(t);
  if (parenMatch != null) {
    final prefix = parenMatch.group(1)!.trim();
    final inner = parenMatch.group(2)!.trim();
    final mappedPrefix = switch (prefix) {
      'إدارة الحقول' => 'Fields Management',
      'الحقول والقطاعات' => 'Fields & Plots',
      'المزارع الموثقة' => 'Registered Farms',
      'المزارع المسجلة' => 'Registered Farms',
      'الحجوزات' => 'Reservations',
      'قائمة المنتجات' => 'Products List',
      'الكل' => 'All',
      'عاجلة' => 'Urgent',
      'متوسطة' => 'Medium',
      'منخفضة' => 'Low',
      'تمت معالجتها مؤخرًا' => 'Recently Completed',
      'متصل' => 'Connected',
      'غير متصل' => 'Offline',
      'بحاجة لصيانة' => 'Maintenance',
      'سليم' => 'Healthy',
      'مريض' => 'Infected',
      'غير محدد' => 'Unclassified',
      'التقارير المخصصة المنشأة' => 'Created Custom Reports',
      'مؤكدة' => 'Confirmed',
      'متابعة حسابات المزارعين المسجلين ومزارعهم وحالة التفعيل' =>
        'Registered farmer accounts, farms & status',
      _ => null,
    };
    if (mappedPrefix != null) {
      return '$mappedPrefix ($inner)';
    }
  }

  if (t.startsWith('حقول ')) return 'Fields — ${t.substring(5)}';
  if (t.startsWith('المحصول: ')) return 'Crop: ${tr(t.substring(9))}';
  if (t.startsWith('المحصول المسجل سابقاً: ')) {
    return 'Previously saved crop: ${t.substring(23)}';
  }
  if (t.startsWith('الموقع المسجل سابقاً: ')) {
    return 'Previously saved location: ${t.substring(22)}';
  }
  if (t.startsWith('حالة الملف: ')) {
    return 'Profile Status: ${tr(t.substring(12).trim())}';
  }
  if (t.startsWith('محافظة ')) {
    return t
        .replaceFirst('محافظة ', 'Gov: ')
        .replaceAll(' مزارع', ' farms')
        .replaceAll(' أجهزة', ' devices');
  }
  if (t.contains('• إجمالي المساحة ')) {
    return t
        .replaceFirst('إجمالي المساحة ', 'Total Area ')
        .replaceFirst(' هكتار', ' ha');
  }
  if (t.endsWith(' هكتار')) {
    return '${t.substring(0, t.length - 6)} ha';
  }
  if (t.endsWith(' حساسات')) {
    return '${t.substring(0, t.length - 7)} sensors';
  }
  if (t.endsWith(' متصلة')) {
    return '${t.substring(0, t.length - 6)} connected';
  }
  if (t.endsWith(' مستشعر نشط')) {
    return '${t.substring(0, t.length - 11)} active sensors';
  }
  if (t.endsWith(' منتجات')) {
    return '${t.substring(0, t.length - 7)} products';
  }
  if (t.endsWith(' منتج')) {
    return '${t.substring(0, t.length - 5)} products';
  }
  if (t.endsWith(' طلبات نشطة')) {
    return '${t.substring(0, t.length - 11)} active requests';
  }
  if (t.endsWith(' جهاز')) {
    return '${t.substring(0, t.length - 5)} devices';
  }
  if (t.endsWith(' أجهزة')) {
    return '${t.substring(0, t.length - 6)} devices';
  }
  if (t.endsWith(' مزارع')) {
    return '${t.substring(0, t.length - 6)} farmers';
  }
  if (t.endsWith(' تشخيص')) {
    return '${t.substring(0, t.length - 6)} diagnoses';
  }
  if (t.endsWith(' أمراض')) {
    return '${t.substring(0, t.length - 6)} diseases';
  }
  if (t.endsWith(' معالجات')) {
    return '${t.substring(0, t.length - 8)} treatments';
  }
  if (t.endsWith(' قواعد')) {
    return '${t.substring(0, t.length - 6)} rules';
  }
  if (t.endsWith(' مراجع')) {
    return '${t.substring(0, t.length - 6)} references';
  }
  if (t.endsWith(' مشاهدة')) {
    return '${t.substring(0, t.length - 7)} views';
  }
  if (t.startsWith('كل ') && t.endsWith(' دقيقة')) {
    return 'Every ${t.substring(3, t.length - 6)} min';
  }
  if (t.endsWith(' دقيقة')) {
    return '${t.substring(0, t.length - 6)} min';
  }
  if (t.startsWith('ترتيب حسب ')) {
    return 'Sort by ${tr(t.substring(10))}';
  }
  if (t.startsWith('المنتج المحدد: ')) {
    return 'Selected product: ${t.substring(15)}';
  }
  if (t.startsWith('السعر: ')) {
    return 'Price: ${t.substring(7)}';
  }
  if (t.startsWith('الكمية: ')) {
    return 'Quantity: ${t.substring(8)}';
  }
  if (t.startsWith('المزرعة المرتبطة: ')) {
    return 'Linked Farm: ${t.substring(18)}';
  }
  if (t.startsWith('آخر تحديث: ')) {
    return 'Last updated: ${tr(t.substring(11))}';
  }
  if (t.startsWith('المعرف: ')) {
    return 'ID: ${t.substring(8)}';
  }
  if (t.startsWith('بروتوكول: ')) {
    return 'Protocol: ${t.substring(10)}';
  }
  if (t.startsWith('حالة المؤشر: ')) {
    return 'Indicator: ${tr(t.substring(13))}';
  }
  if (t.startsWith('الإجراء الموصى به: ')) {
    return 'Recommended action: ${t.substring(19)}';
  }
  if (t.startsWith('دقة %')) {
    return 'Confidence ${t.substring(5)}%';
  }
  if (t.startsWith('دقة النموذج: ')) {
    return 'Model confidence: ${t.substring(13)}';
  }
  if (t.startsWith('نسبة الثقة: ')) {
    return 'Confidence: ${t.substring(12)}';
  }
  if (t.startsWith('مراجعة التشخيص ')) {
    return 'Review Diagnosis ${t.substring(15)}';
  }
  if (t.startsWith('المزارع: ')) {
    return 'Farmer: ${t.substring(9)}';
  }
  if (t.startsWith('تم توثيق تنفيذ الإجراء: ')) {
    return 'Action documented: ${t.substring(24)}';
  }
  if (t.startsWith('تم حذف ')) {
    return 'Deleted ${t.substring(7)}';
  }
  if (t.startsWith('تم نسخ ')) {
    return 'Copied ${t.substring(7)}';
  }
  if (t.startsWith('تم إيقاف حساب المزارع ')) {
    return 'Suspended farmer account: ${t.substring(22)}';
  }
  if (t.startsWith('تم تفعيل حساب المزارع ')) {
    return 'Activated farmer account: ${t.substring(22)}';
  }
  if (t.startsWith('تم اعتماد نتيجة التشخيص ')) {
    return 'Verified diagnosis ${t.substring(24)}';
  }
  if (t.startsWith('تم إرسال إشارة إعادة تشغيل للجهاز ')) {
    return 'Restart signal sent to device ${t.substring(34)}';
  }
  if (t.startsWith('تم تفعيل وضع المعايرة والفحص الفني للجهاز ')) {
    return 'Calibration check enabled for ${t.substring(43)}';
  }
  if (t.startsWith('تصنيف: ')) {
    return t
        .replaceFirst('تصنيف: ', 'Category: ')
        .replaceFirst('الحضانة: ', 'Incubation: ');
  }
  if (t.startsWith('المرض المستهدف: ')) {
    return t
        .replaceFirst('المرض المستهدف: ', 'Target Disease: ')
        .replaceFirst('الجرعة: ', 'Dosage: ');
  }
  if (t.startsWith('فترة الأمان: ')) {
    return 'Safety Interval: ${t.substring(13)}';
  }
  if (t.startsWith('المؤشر: ')) {
    return t
        .replaceFirst('المؤشر: ', 'Metric: ')
        .replaceFirst('النطاق المعتمد: ', 'Range: ')
        .replaceFirst('الأولوية: ', 'Priority: ');
  }
  if (t.contains(' قراءة') && t.contains('•')) {
    return t.replaceAll(' قراءة', ' reads');
  }
  if (t.contains(' مزارع • ') && t.contains(' أجهزة متصلة')) {
    return t
        .replaceAll(' مزارع', ' farms')
        .replaceAll(' أجهزة متصلة', ' connected devices');
  }
  if (t.startsWith('أحدث ') && t.contains(' قراءات مسجلة')) {
    final m = RegExp(r'^أحدث (\d+)').firstMatch(t);
    if (m != null) {
      return 'Latest ${m.group(1)} recorded readings (newest first)';
    }
  }
  if (t.startsWith('هل تريد حذف ')) {
    return t
        .replaceFirst('هل تريد حذف ', 'Delete ')
        .replaceFirst(' من ', ' from ')
        .replaceAll('؟', '?');
  }
  if (t.startsWith('هل أنت متأكد من حذف ')) {
    return t
        .replaceFirst('هل أنت متأكد من حذف ', 'Are you sure you want to delete ')
        .replaceFirst(' من سجل الأمراض؟', ' from the diseases catalog?')
        .replaceAll('؟', '?');
  }
  if (t.startsWith('تم تأكيد الصورة')) {
    return t
        .replaceFirst('تم تأكيد الصورة', 'Photo confirmed')
        .replaceFirst('وربطها بـ ', 'and linked to ');
  }
  if (t.startsWith('تم تأكيد صورة ورقة البن')) {
    return t
        .replaceFirst('تم تأكيد صورة ورقة البن وربطها بـ ', 'Coffee leaf photo confirmed and linked to ');
  }
  if (t.startsWith('تم حفظ الصورة الأصلية')) {
    return 'Original photo saved and 1:1 preprocessed copy ready.';
  }
  if (t.startsWith('تم تسجيل ')) {
    return t
        .replaceFirst('تم تسجيل ', 'Registered ')
        .replaceFirst(' وربطه بـ ', ' and linked to ')
        .replaceFirst(' بنجاح', ' successfully');
  }

  return text;
}
