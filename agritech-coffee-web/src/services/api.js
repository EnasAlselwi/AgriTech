/**
 * طبقة خدمات الاتصال بواجهة برمجة التطبيقات (API Service Layer) لمنصة AgriTech / AgriMarket.
 *
 * الوظيفة الأساسية: عزل جميع طلبات HTTP، وإدارة توكن المصادقة (Sanctum)،
 * وتوحيد معالجة الأخطاء وتحويل وحدات الأسعار والكميات بين خادم Laravel وواجهة React.
 * المدخلات: إعدادات البيئة (VITE_API_BASE_URL و VITE_USE_MOCK_API) ومعطيات الاستدعاء من طبقة السياق (Context).
 * المخرجات: دوال جاهزة ومهيكلة للمصادقة، البيانات المرجعية، المنتجات، السلة، طلبات الحجز، والإعدادات.
 */

// استخراج عنوان الخادم الأساسي مع إزالة الشرطات المائلة الزائدة في نهايته
const API_BASE_URL = (import.meta.env.VITE_API_BASE_URL || 'http://127.0.0.1:8000/api/v1').replace(/\/+$/, '');

/**
 * استخراج أصل الخادم (Origin) من عنوان الـ API لحل روابط الصور النسبية مثل /storage/...
 * المدخلات: رابط الـ API الأساسي (API_BASE_URL).
 * المخرجات: أصل الخادم الصالح مثل http://127.0.0.1:8000.
 */
function resolveApiOrigin(baseUrl) {
  try {
    return new URL(baseUrl).origin;
  } catch (error) {
    console.warn('تعذر تحليل رابط API_BASE_URL، سيتم استخدام الأصل المحلي الافتراضي:', error);
    return 'http://127.0.0.1:8000';
  }
}

const API_ORIGIN = resolveApiOrigin(API_BASE_URL);

// تحديد وضع التشغيل: يعمل بالاتصال الحقيقي فقط إذا ضُبط VITE_USE_MOCK_API=false صراحةً
export const USE_MOCK_API = import.meta.env.VITE_USE_MOCK_API !== 'false';

// ثوابت التحويل الرقمية المطابقة لخادم Laravel:
// الكميات × 1000، الأسعار × 100، وسعر الصرف × 10000 لتفادي أخطاء الكسور العشرية
export const QUANTITY_SCALE = 1000;
export const MONEY_SCALE = 100;
export const EXCHANGE_RATE_SCALE = 10000;

// مفتاح حفظ رمز Laravel Sanctum في التخزين المحلي (لا يُحفظ Firebase ID Token هنا أبداً)
const AUTH_TOKEN_KEY = 'agritech_auth_token';

// المسارات الموحدة لنقاط نهاية Laravel المطابقة لعقد OpenAPI وملف routes/api.php
export const ENDPOINTS = {
  auth: {
    register: '/auth/register',
    login: '/auth/login',
    social: '/auth/social',
    google: '/auth/google',
    logout: '/auth/logout',
    me: '/auth/me',
  },
  referenceData: {
    all: '/reference-data',
    governorates: '/governorates',
    districtsByGovernorate: (id) => `/governorates/${id}/districts`,
    cropCategories: '/crop-categories',
    crops: '/crops',
    varietiesByCrop: (id) => `/crops/${id}/varieties`,
  },
  products: {
    list: '/products',
    details: (id) => `/products/${id}`,
    reviews: (id) => `/products/${id}/reviews`,
  },
  cart: {
    get: '/cart',
    addItem: '/cart/items',
    updateItem: (id) => `/cart/items/${id}`,
    removeItem: (id) => `/cart/items/${id}`,
    clear: '/cart/items',
  },
  orders: {
    list: '/reservation-orders',
    create: '/reservation-orders',
    createFromCart: '/reservation-orders/from-cart',
    details: (id) => `/reservation-orders/${id}`,
  },
  settings: {
    public: '/settings/exchange-rate',
    exchangeRate: '/settings/exchange-rate',
    admin: '/admin/settings',
  },
  supportTickets: {
    list: '/support-tickets',
    create: '/support-tickets',
    details: (id) => `/support-tickets/${id}`,
  },
};

/**
 * تحويل الكمية العشرية الظاهرة للمستخدم إلى عدد صحيح مضروب في 1000 لإرساله إلى Laravel.
 * المدخلات: quantity (رقم أو نص رقمي يمثل الكمية بالوحدة).
 * المخرجات: عدد صحيح غير سالب (0 عند القيم غير الصالحة).
 */
export function toScaledQuantity(quantity) {
  const num = Number(quantity);
  if (!Number.isFinite(num) || num <= 0) return 0;
  return Math.round(num * QUANTITY_SCALE);
}

/**
 * تحويل الكمية الصحيحة القادمة من Laravel (المقاسة بـ ×1000) إلى رقم عشري للعرض في الواجهة.
 * المدخلات: raw (القيمة الخام من الخادم).
 * المخرجات: رقم عشري للكمية الفعلية (0 عند القيم الفارغة أو غير الصالحة).
 */
export function fromScaledQuantity(raw) {
  if (raw === null || raw === undefined || raw === '') return 0;
  const num = Number(raw);
  if (!Number.isFinite(num) || num <= 0) return 0;
  return num / QUANTITY_SCALE;
}

/**
 * تنسيق الكمية العشرية نصياً مع إزالة الأصفار الزائدة بعد الفاصلة العشرية.
 * المدخلات: quantity (القيمة العشرية للكمية).
 * المخرجات: نص منسق بدون أصفار زائدة (مثال: 2.5 أو 1).
 */
export function formatQuantity(quantity) {
  const num = Number(quantity);
  if (!Number.isFinite(num) || num <= 0) return '0';
  return num.toFixed(3).replace(/0+$/, '').replace(/\.$/, '');
}

/**
 * توحيد مفتاح التصنيف النصي القادم من الخادم لاستخدامه في الفلترة دون اختلاق تصنيفات وهمية.
 * المدخلات: value (نص التصنيف أو طريقة المعالجة).
 * المخرجات: نص موحد بأحرف صغيرة أو null إذا كان فارغاً.
 */
export function normalizeClassificationKey(value) {
  const raw = String(value || '').trim();
  if (!raw) return null;
  return raw.toLowerCase();
}

/**
 * تحويل مسار الصورة النسبي المخزن في Laravel إلى رابط HTTP كامل صالح للعرض.
 * المدخلات: rawPath (مسار الصورة النسبي أو الكامل).
 * المخرجات: رابط الصورة النهائي أو الصورة الافتراضية عند الغياب.
 */
export function resolveMediaUrl(rawPath) {
  const path = String(rawPath || '').trim();
  if (!path) return '/images/coffee-1.jpg';
  if (path.startsWith('http://') || path.startsWith('https://')) return path;
  if (path.startsWith('/storage/')) return `${API_ORIGIN}${path}`;
  if (path.startsWith('storage/')) return `${API_ORIGIN}/${path}`;
  return path;
}

/**
 * وحدة إدارة رمز المصادقة (Sanctum Token) في التخزين المحلي للمتصفح بأمان.
 * المدخلات/المخرجات: قراءة الرمز، حفظه، أو حذفه مع تنبيه صريح عند تعذر الوصول للتخزين.
 */
export const tokenStorage = {
  // استرجاع التوكن المخزن مع معالجة حالات حظر التخزين المحلي في المتصفح
  getToken: () => {
    try {
      return localStorage.getItem(AUTH_TOKEN_KEY) || null;
    } catch (error) {
      console.warn('تعذر قراءة رمز التوثيق من التخزين المحلي:', error);
      return null;
    }
  },

  // حفظ التوكن بعد تنظيف المسافات أو حذفه إذا كانت القيمة فارغة
  setToken: (token) => {
    try {
      if (token) {
        localStorage.setItem(AUTH_TOKEN_KEY, String(token).trim());
      } else {
        localStorage.removeItem(AUTH_TOKEN_KEY);
      }
    } catch (error) {
      console.warn('تعذر حفظ رمز التوثيق محلياً:', error);
    }
  },

  // إزالة التوكن عند تسجيل الخروج أو انتهاء الجلسة
  removeToken: () => {
    try {
      localStorage.removeItem(AUTH_TOKEN_KEY);
    } catch (error) {
      console.warn('تعذر حذف رمز التوثيق محلياً:', error);
    }
  },
};

/**
 * فئة خطأ مخصصة لتمثيل أخطاء الـ API بشكل موحد يشمل كود الحالة وأخطاء الحقول.
 */
export class ApiError extends Error {
  constructor(message, status = 500, errors = null, data = null) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.errors = errors;
    this.data = data;
  }
}

/**
 * بناء معاملات الاستعلام القياسية للقوائم المرقّمة (Pagination) مع حدود آمنة.
 * المدخلات: كائن يحتوي على page و per_page والحد الأقصى المسموح به، بالإضافة لحقول تصفية اختيارية.
 * المخرجات: نص الاستعلام جاهز للإلحاق بالرابط (مثل ?page=1&per_page=12) أو نص فارغ.
 */
function buildListQueryString({ page = 1, per_page = 12, maxPerPage = 50, extraParams = {} } = {}) {
  const safePage = Math.max(1, Number(page) || 1);
  const safePerPage = Math.min(Math.max(1, Number(per_page) || 12), maxPerPage);
  const params = new URLSearchParams();

  params.append('page', String(safePage));
  params.append('per_page', String(safePerPage));

  Object.entries(extraParams).forEach(([key, value]) => {
    if (value !== undefined && value !== null && String(value).trim() !== '') {
      params.append(key, String(value));
    }
  });

  const serialized = params.toString();
  return serialized ? `?${serialized}` : '';
}

/**
 * تحليل نص استجابة HTTP بأمان وتحويله إلى JSON أو رسالة نصية واضحة عند فشل التحليل.
 * المدخلات: response (كائن Response من fetch).
 * المخرجات: كائن البيانات المستخلص من الاستجابة.
 */
async function parseResponsePayload(response) {
  const text = await response.text();
  if (!text || text.trim().length === 0) {
    return { success: response.ok };
  }

  try {
    return JSON.parse(text);
  } catch (parseError) {
    console.warn('استجابة الخادم ليست بصيغة JSON صالحة:', parseError);
    return { message: text };
  }
}

/**
 * مطابقة رسائل أخطاء الخادم الإنجليزية المعروفة وتحويلها إلى رسائل عربية واضحة للمستخدم.
 * المدخلات: rawMessage (رسالة الخطأ القادمة من الخادم).
 * المخرجات: الرسالة المعربة عند التطابق أو النص الأصلي كما هو.
 */
function translateServerErrorMessage(rawMessage) {
  const message = String(rawMessage || '').trim();
  if (!message) {
    return '';
  }

  const lower = message.toLowerCase();

  // تعريب رسالة تجاوز الكمية المطلوبة للمخزون المتاح
  if (lower.includes('requested quantity exceeds available product stock')) {
    return 'الكمية المطلوبة تتجاوز المخزون المتاح حالياً لهذا المحصول';
  }

  // تعريب رسائل التحقق والمصادقة الشائعة لنموذج تذاكر الدعم والتواصل
  if (lower.includes('unauthenticated')) {
    return 'يرجى تسجيل الدخول بحسابك أولاً لإرسال وحفظ تذكرة الدعم.';
  }
  if (lower.includes('issue type') && (lower.includes('invalid') || lower.includes('required'))) {
    return 'يرجى اختيار تصنيف استفسار صالح.';
  }
  if (lower.includes('issue details') && lower.includes('required')) {
    return 'يرجى كتابة تفاصيل الرسالة قبل الإرسال.';
  }
  if (lower.includes('issue details') && (lower.includes('2000') || lower.includes('greater than'))) {
    return 'يجب ألا تتجاوز تفاصيل الرسالة 2000 حرف.';
  }

  return message;
}

/**
 * تحويل رمز حالة HTTP غير الناجح إلى رسالة خطأ عربية واضحة ومفهومة للمستخدم.
 * المدخلات: status (كود الحالة), jsonResult (محتوى الرد), isLoginEndpoint (هل الطلب لمسار تسجيل الدخول).
 * المخرجات: نص الرسالة الموحدة للخطأ.
 */
function resolveHttpErrorMessage(status, jsonResult, isLoginEndpoint) {
  const fieldErrors = jsonResult?.errors || null;
  const serverMessage = translateServerErrorMessage(jsonResult?.message);

  // استخراج أول رسالة تحقق لحقول النماذج عند أخطاء 422 وتعريب الرسائل المعروفة منها
  if (status === 422 && fieldErrors && typeof fieldErrors === 'object') {
    const firstErrorList = Object.values(fieldErrors).flat();
    if (firstErrorList.length > 0) {
      return translateServerErrorMessage(firstErrorList[0]);
    }
  }

  if (status === 401) {
    return serverMessage || (isLoginEndpoint
      ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'
      : 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مجدداً.');
  }
  if (status === 403) {
    return serverMessage || 'ليس لديك الصلاحية الكافية لإتمام هذا الإجراء.';
  }
  if (status === 404) {
    return serverMessage || 'العنصر المطلوب غير موجود على الخادم.';
  }
  if (status === 409) {
    return serverMessage || 'البيانات المدخلة مسجلة مسبقاً في النظام.';
  }
  if (status >= 500) {
    return serverMessage || 'حدث خطأ في خادم النظام، يرجى المحاولة لاحقاً.';
  }

  return serverMessage || `خطأ في الاتصال بالخادم (${status})`;
}

/**
 * الدالة المركزية الموحدة لتنفيذ جميع طلبات HTTP نحو خادم Laravel وإدارة التوكن والأخطاء.
 * المدخلات: endpoint (المسار النسبي أو الكامل)، options (خيارات fetch مثل method و body و headers).
 * المخرجات: بيانات JSON الناجحة، أو رمي ApiError برسالة واضحة عند الفشل.
 */
export async function apiRequest(endpoint, options = {}) {
  const url = endpoint.startsWith('http://') || endpoint.startsWith('https://')
    ? endpoint
    : `${API_BASE_URL}${endpoint.startsWith('/') ? '' : '/'}${endpoint}`;

  // إرفاق توكن Sanctum تلقائياً في الترويسة عند وجوده
  const token = tokenStorage.getToken();
  const headers = {
    Accept: 'application/json',
    'Content-Type': 'application/json; charset=utf-8',
    ...(token ? { Authorization: `Bearer ${token}` } : {}),
    ...(options.headers || {}),
  };

  try {
    const response = await fetch(url, { ...options, headers });

    // معالجة استجابة الحذف أو النجاح الفارغة (204 No Content)
    if (response.status === 204) {
      return { success: true };
    }

    const jsonResult = await parseResponsePayload(response);
    if (response.ok) {
      return jsonResult;
    }

    // عند انتهاء صلاحية التوكن (401) في المسارات المحمية: إزالة التوكن وإشعار الواجهة
    const isLoginEndpoint = url.endsWith(ENDPOINTS.auth.login) || url.endsWith(ENDPOINTS.auth.social);
    if (response.status === 401) {
      tokenStorage.removeToken();
      if (!isLoginEndpoint && typeof window !== 'undefined') {
        window.dispatchEvent(new CustomEvent('agritech:unauthorized'));
      }
    }

    const errorMessage = resolveHttpErrorMessage(response.status, jsonResult, isLoginEndpoint);
    throw new ApiError(errorMessage, response.status, jsonResult?.errors || null, jsonResult);
  } catch (error) {
    if (error instanceof ApiError) {
      throw error;
    }
    // تغليف أخطاء الشبكة أو انقطاع الخادم برسالة عربية صريحة
    throw new ApiError(
      'تعذر الاتصال بخادم المنصة. يرجى التأكد من تشغيل خادم Laravel المحلي أو اتصال الإنترنت.',
      0,
      null,
      { cause: error?.message || String(error) }
    );
  }
}

/**
 * استخراج الأسعار المزدوجة (USD و YER) من بنية display_prices القادمة من الخادم.
 * المدخلات: displayPrices (كائن الأسعار المزدوج)، fallbackMinor (السعر البديل بوحدة السنت/الفلس)، fallbackCurrency، isScaledMinor.
 * المخرجات: كائن موحد يضم العملة الأصلية والسعر الأصلي وسعر الدولار والريال وسعر الصرف.
 */
export function parseDisplayPrices(displayPrices, fallbackMinor = 0, fallbackCurrency = 'USD', isScaledMinor = true) {
  if (displayPrices && typeof displayPrices === 'object') {
    const originalCurrency = displayPrices.original_currency || fallbackCurrency || 'USD';
    const originalPrice = displayPrices.original_amount_minor !== undefined
      ? Number(displayPrices.original_amount_minor) / MONEY_SCALE
      : (isScaledMinor ? Number(fallbackMinor || 0) / MONEY_SCALE : Number(fallbackMinor || 0));
    const usdPrice = displayPrices.usd_minor !== undefined
      ? Number(displayPrices.usd_minor) / MONEY_SCALE
      : (originalCurrency === 'USD' ? originalPrice : null);
    const yerPrice = displayPrices.yer_minor !== undefined
      ? Number(displayPrices.yer_minor) / MONEY_SCALE
      : (originalCurrency === 'YER' ? originalPrice : null);
    const rate = displayPrices.exchange_rate_usd_to_yer !== undefined
      ? Number(displayPrices.exchange_rate_usd_to_yer) / EXCHANGE_RATE_SCALE
      : null;

    return {
      currency: originalCurrency,
      originalPrice,
      usdPrice,
      yerPrice,
      exchangeRate: Number.isFinite(rate) && rate > 0 ? rate : null,
    };
  }

  const currency = fallbackCurrency || 'USD';
  const originalPrice = isScaledMinor
    ? Number(fallbackMinor || 0) / MONEY_SCALE
    : Number(fallbackMinor || 0);

  return {
    currency,
    originalPrice,
    usdPrice: currency === 'USD' ? originalPrice : null,
    yerPrice: currency === 'YER' ? originalPrice : null,
    exchangeRate: null,
  };
}

/**
 * تطبيع بيانات المنتج القادم من Laravel (تحويل الأسعار ÷ 100 والكميات ÷ 1000 وحل روابط الصور).
 * المدخلات: p (كائن المنتج الخام من الـ API أو البيانات المحلية).
 * المخرجات: كائن منتج موحد جاهز للعرض في البطاقات والنوافذ، أو null عند غياب البيانات.
 */
export function formatApiProduct(p) {
  if (!p) return null;

  // تمييز منتجات Laravel التي تعتمد وحدات القياس الصحيحة (×100 للأسعار و×1000 للكميات)
  const isLaravelProduct = p.product_id !== undefined || p.display_prices !== undefined;
  const rawImages = p.images || p.product_images || [];
  const rawPrimaryImg = (Array.isArray(rawImages) && rawImages.find((img) => img.is_primary)?.image_url)
    || (Array.isArray(rawImages) && rawImages[0]?.image_url)
    || (Array.isArray(rawImages) && rawImages[0]?.url)
    || p.image_url
    || '/images/coffee-1.jpg';
  const primaryImg = resolveMediaUrl(rawPrimaryImg);

  // استخراج مفتاح التصنيف الفعلي من الخادم دون اختلاق تصنيف غير موجود
  const rawCategories = p.categories || p.product_categories || [];
  const backendProcessingMethod = p.processing_method ? String(p.processing_method).trim() : '';
  const categoryKey = (Array.isArray(rawCategories) && rawCategories[0]?.code)
    || (Array.isArray(rawCategories) && normalizeClassificationKey(rawCategories[0]?.variety_name))
    || (Array.isArray(rawCategories) && normalizeClassificationKey(rawCategories[0]?.name))
    || (p.category ? normalizeClassificationKey(p.category) : null)
    || normalizeClassificationKey(backendProcessingMethod);

  const fallbackName = p.product_name || p.name || '';
  const nameAr = p.product_name_ar || fallbackName || 'محصول بن فاخر';
  const nameEn = p.product_name_en || fallbackName || 'Specialty Coffee';

  const pricing = parseDisplayPrices(
    p.display_prices,
    p.price,
    p.currency || 'USD',
    isLaravelProduct
  );

  const normalizedQuantity = isLaravelProduct
    ? fromScaledQuantity(p.available_quantity)
    : Number(p.available_quantity || 0);

  const farm = p.farm || {};
  const farmer = farm.farmer || {};
  const unit = p.unit_of_measure || 'kg';

  return {
    ...p,
    id: p.product_id || p.id,
    product_id: p.product_id || p.id,
    name: nameAr,
    name_en: nameEn,
    price: pricing.originalPrice,
    currency: pricing.currency,
    price_usd: pricing.usdPrice,
    price_yer: pricing.yerPrice,
    display_prices: p.display_prices || null,
    exchange_rate_usd_to_yer: pricing.exchangeRate,
    available_quantity: normalizedQuantity,
    available_quantity_formatted: formatQuantity(normalizedQuantity),
    unit_of_measure: unit,
    weight: p.weight || `1 ${unit}`,
    processing_method: backendProcessingMethod || null,
    roast_level: backendProcessingMethod || p.roast_level || '',
    roast_level_en: p.roast_level_en || backendProcessingMethod || '',
    origin: p.agricultural_region || farm.governorate || p.origin || 'اليمن',
    origin_en: p.origin_en || p.agricultural_region || farm.governorate || 'Yemen',
    description: p.description || '',
    description_en: p.description_en || p.description || '',
    image_url: primaryImg,
    badge: p.badge || (normalizedQuantity > 0 ? 'محاصيل مختصة' : 'نفدت الكمية'),
    badge_en: p.badge_en || (normalizedQuantity > 0 ? 'Specialty' : 'Out of Stock'),
    is_reservable: p.is_reservable !== undefined ? Boolean(p.is_reservable) : normalizedQuantity > 0,
    farmer_name: farmer.full_name || farm.farm_name || p.farmer_name || (p.farm_id ? `مزرعة رقم ${p.farm_id}` : 'مزارع محلي'),
    farmer_name_en: p.farmer_name_en || farmer.full_name || farm.farm_name || 'Local Farmer',
    category: categoryKey,
    images: Array.isArray(rawImages)
      ? rawImages.map((img) => ({ ...img, image_url: resolveMediaUrl(img.image_url || img.url) }))
      : [],
    categories: Array.isArray(rawCategories) ? rawCategories : [],
  };
}

/**
 * تطبيع عنصر السلة القادم من GET /api/v1/cart مع فك ترميز الكميات وإجماليات السطر.
 * المدخلات: item (كائن عنصر السلة من الخادم).
 * المخرجات: كائن عنصر سلة موحد جاهز لطبقة CartContext، أو null عند الغياب.
 */
export function formatApiCartItem(item) {
  if (!item) return null;
  const formattedProduct = item.product ? formatApiProduct(item.product) : null;
  const quantity = fromScaledQuantity(item.quantity);
  const lineTotals = parseDisplayPrices(
    item.display_line_totals,
    item.line_total_minor,
    formattedProduct?.currency || 'USD',
    true
  );

  return {
    ...(formattedProduct || {}),
    cart_item_id: item.cart_item_id,
    cartItemId: `srv-${item.cart_item_id}`,
    id: item.product_id || formattedProduct?.id,
    product_id: item.product_id || formattedProduct?.product_id,
    quantity,
    quantity_scaled: Number(item.quantity) || 0,
    price: formattedProduct?.price ?? 0,
    currency: formattedProduct?.currency || lineTotals.currency || 'USD',
    price_usd: formattedProduct?.price_usd ?? null,
    price_yer: formattedProduct?.price_yer ?? null,
    line_total: lineTotals.originalPrice,
    line_total_usd: lineTotals.usdPrice,
    line_total_yer: lineTotals.yerPrice,
    display_line_totals: item.display_line_totals || null,
    notes: '',
  };
}

/**
 * تطبيع بيانات طلب الحجز القادم من Laravel (ReservationOrder) وعناصره الفرعية.
 * المدخلات: o (كائن الطلب الخام من الخادم).
 * المخرجات: كائن طلب منسق يشمل الإجماليات وسعر الصرف المحفوظ والعناصر الفرعية.
 */
export function formatApiOrder(o) {
  if (!o) return null;
  const orderId = o.reservation_order_id ?? o.order_id ?? o.id;
  const isLaravelOrder =
    o.reservation_order_id !== undefined ||
    o.display_totals !== undefined ||
    Array.isArray(o.details);

  const rawItems = Array.isArray(o.details)
    ? o.details
    : (Array.isArray(o.order_details)
      ? o.order_details
      : (Array.isArray(o.items) ? o.items : []));

  const totals = parseDisplayPrices(
    o.display_totals,
    o.total_price ?? o.total_amount ?? 0,
    o.currency || 'USD',
    isLaravelOrder
  );

  // استخلاص سعر الصرف الملتقط وقت إنشاء الطلب دون الرجوع لأي سعر صرف ثابت
  const snapshotRate = o.exchange_rate_usd_to_yer !== undefined && o.exchange_rate_usd_to_yer !== null
    ? Number(o.exchange_rate_usd_to_yer) / EXCHANGE_RATE_SCALE
    : totals.exchangeRate;

  const firstDescription = rawItems.find((d) => d?.description)?.description || '';

  return {
    ...o,
    id: orderId !== undefined ? `ORD-${orderId}` : `ORD-${Date.now().toString().slice(-4)}`,
    order_id: orderId,
    reservation_order_id: orderId,
    type: o.type || 'reservation',
    status: o.order_status || o.status || 'pending',
    currency: totals.currency,
    total_price: totals.originalPrice,
    total_price_usd: totals.usdPrice,
    total_price_yer: totals.yerPrice,
    display_totals: o.display_totals || null,
    exchange_rate_usd_to_yer: snapshotRate,
    reservation_expires_at: o.reservation_expires_at || null,
    created_at: o.order_date
      ? String(o.order_date).split('T')[0].split(' ')[0]
      : (o.created_at ? String(o.created_at).split('T')[0] : new Date().toISOString().split('T')[0]),
    notes: o.description || o.notes || firstDescription,
    items: rawItems.map((item) => {
      const qty = item.requested_quantity !== undefined
        ? fromScaledQuantity(item.requested_quantity)
        : (Number(item.quantity) || 1);
      const rawUnit = item.unit_price ?? item.unit_price_at_order ?? item.price ?? 0;
      const unitPrice = (isLaravelOrder || item.unit_price !== undefined)
        ? Number(rawUnit) / MONEY_SCALE
        : Number(rawUnit);
      const prod = item.product ? formatApiProduct(item.product) : null;
      return {
        ...item,
        order_detail_id: item.order_detail_id || item.id,
        product_id: item.product_id,
        name: prod?.name || item.product?.product_name || item.product_name || item.name || 'محصول بن',
        name_en: prod?.name_en || item.product?.product_name || item.name_en || item.name || 'Coffee Lot',
        image_url: prod?.image_url || null,
        unit_of_measure: prod?.unit_of_measure || item.product?.unit_of_measure || 'kg',
        quantity: qty,
        price: unitPrice,
        subtotal: Number((unitPrice * qty).toFixed(2)),
        item_status: item.item_status || 'pending',
      };
    }),
  };
}

/**
 * وحدة خدمات المصادقة وإدارة الحسابات (/api/v1/auth/*) الخاصة بالمشتري.
 */
export const authApi = {
  /**
   * تسجيل حساب مشتري جديد مع تنظيف الحقول وإرسال الدور 'buyer' صراحةً.
   * المدخلات: payload (username, first_name, last_name, email, password, phone).
   * المخرجات: استجابة الخادم متضمنة التوكن وبيانات المستخدم.
   */
  register: async (payload = {}) => {
    const password = payload.password || '';
    const cleanPhone = String(payload.phone || '').replace(/[\s\-_]/g, '').trim();
    const safePayload = {
      username: String(payload.username || '').replace(/\s+/g, '').trim(),
      first_name: String(payload.first_name || '').trim(),
      last_name: String(payload.last_name || '').trim(),
      email: String(payload.email || '').trim().toLowerCase(),
      password,
      password_confirmation: payload.password_confirmation || password,
      role: 'buyer',
      ...(cleanPhone ? { phone: cleanPhone } : {}),
    };

    return apiRequest(ENDPOINTS.auth.register, {
      method: 'POST',
      body: JSON.stringify(safePayload),
    });
  },

  /**
   * تسجيل الدخول بالبريد الإلكتروني وكلمة المرور والحصول على توكن Sanctum.
   * المدخلات: { email, password }.
   * المخرجات: استجابة الخادم متضمنة التوكن وبيانات المستخدم.
   */
  login: async ({ email, password }) => {
    const safePayload = {
      email: String(email || '').trim().toLowerCase(),
      password,
    };

    return apiRequest(ENDPOINTS.auth.login, {
      method: 'POST',
      body: JSON.stringify(safePayload),
    });
  },

  /**
   * مصادقة حساب المشتري عبر Firebase ID Token لمزودي Google أو Facebook.
   * المدخلات: { provider, id_token }.
   * المخرجات: استجابة الخادم متضمنة توكن Sanctum الصادر عن Laravel.
   */
  socialLogin: async ({ provider, id_token }) => {
    return apiRequest(ENDPOINTS.auth.social, {
      method: 'POST',
      body: JSON.stringify({
        provider: String(provider || '').toLowerCase(),
        id_token,
      }),
    });
  },

  /**
   * تسجيل الخروج من الخادم وإزالة توكن Sanctum من المتصفح في جميع الأحوال.
   * المخرجات: وعد يكتمل بعد تنظيف الجلسة محلياً.
   */
  logout: async () => {
    try {
      await apiRequest(ENDPOINTS.auth.logout, { method: 'POST' });
    } finally {
      tokenStorage.removeToken();
    }
  },

  /**
   * جلب بيانات المستخدم الموثق حالياً من الخادم عبر التوكن المحفوظ.
   * المخرجات: كائن المستخدم الحالي من الخادم.
   */
  getCurrentUser: async () => {
    return apiRequest(ENDPOINTS.auth.me, { method: 'GET' });
  },
};

/**
 * وحدة جلب البيانات المرجعية ثنائية اللغة (المحافظات، المديريات، الفئات، المحاصيل، الأصناف).
 */
export const referenceDataApi = {
  // جلب جميع القوائم المرجعية دفعة واحدة
  getAll: async () => apiRequest(ENDPOINTS.referenceData.all, { method: 'GET' }),
  // جلب قائمة المحافظات
  getGovernorates: async () => apiRequest(ENDPOINTS.referenceData.governorates, { method: 'GET' }),
  // جلب مديريات محافظة محددة عبر معرفها
  getDistricts: async (governorateId) => apiRequest(ENDPOINTS.referenceData.districtsByGovernorate(governorateId), { method: 'GET' }),
  // جلب فئات المحاصيل
  getCropCategories: async () => apiRequest(ENDPOINTS.referenceData.cropCategories, { method: 'GET' }),
  // جلب قائمة المحاصيل
  getCrops: async () => apiRequest(ENDPOINTS.referenceData.crops, { method: 'GET' }),
  // جلب أصناف محصول محدد عبر معرفه
  getVarieties: async (cropId) => apiRequest(ENDPOINTS.referenceData.varietiesByCrop(cropId), { method: 'GET' }),
};

/**
 * وحدة خدمات استعراض المنتجات المعتمدة وتفاصيلها وتقييماتها (/api/v1/products).
 */
export const productsApi = {
  /**
   * جلب قائمة المنتجات المعتمدة من المتجر مع دعم الترقيم والبحث والفرز.
   * المدخلات: { page, per_page, search, sort }.
   * المخرجات: استجابة الخادم التي تحتوي على مصفوفة المنتجات في الحقل data.
   */
  list: async ({ page = 1, per_page = 12, search, sort } = {}) => {
    const cleanSearch = search ? String(search).trim().slice(0, 100) : '';
    const validSort = sort && ['newest', 'price_asc', 'price_desc'].includes(sort) ? sort : '';
    const query = buildListQueryString({
      page,
      per_page,
      maxPerPage: 50,
      extraParams: { search: cleanSearch, sort: validSort },
    });
    return apiRequest(`${ENDPOINTS.products.list}${query}`, { method: 'GET' });
  },

  /**
   * جلب تفاصيل منتج محدد بالمعرف.
   * المدخلات: id (معرف المنتج).
   * المخرجات: تفاصيل المنتج المعتمد وتقييماته.
   */
  getById: async (id) => {
    return apiRequest(ENDPOINTS.products.details(id), { method: 'GET' });
  },

  /**
   * إرسال تقييم لمنتج مرتبط بطلب حجز مكتمل للمشتري وفق عقد Laravel.
   * المدخلات: productId، وبيانات التقييم { reservation_order_id, rating_stars, comment }.
   * المخرجات: استجابة الخادم بتأكيد حفظ التقييم.
   */
  submitReview: async (productId, { reservation_order_id, rating_stars, comment }) => {
    return apiRequest(ENDPOINTS.products.reviews(productId), {
      method: 'POST',
      body: JSON.stringify({ reservation_order_id, rating_stars, comment }),
    });
  },
};

/**
 * وحدة خدمات سلة التسوق المرتبطة بالخادم (/api/v1/cart) مع تحجيم الكميات ×1000.
 */
export const cartApi = {
  // جلب محتويات السلة الحالية للمشتري الموثق
  get: async () => apiRequest(ENDPOINTS.cart.get, { method: 'GET' }),

  // إضافة منتج جديد للسلة بعد تحويل الكمية إلى وحدة ×1000 الصحيحة
  addItem: async ({ product_id, quantity }) => apiRequest(ENDPOINTS.cart.addItem, {
    method: 'POST',
    body: JSON.stringify({
      product_id: Number(product_id),
      quantity: Math.max(1, toScaledQuantity(quantity)),
    }),
  }),

  // تحديث كمية عنصر موجود في السلة
  updateItem: async (cartItemId, quantity) => apiRequest(ENDPOINTS.cart.updateItem(cartItemId), {
    method: 'PATCH',
    body: JSON.stringify({
      quantity: Math.max(1, toScaledQuantity(quantity)),
    }),
  }),

  // حذف عنصر محدد من السلة
  removeItem: async (cartItemId) => apiRequest(ENDPOINTS.cart.removeItem(cartItemId), {
    method: 'DELETE',
  }),

  // تفريغ السلة بالكامل
  clear: async () => apiRequest(ENDPOINTS.cart.clear, {
    method: 'DELETE',
  }),
};

/**
 * وحدة خدمات إنشاء واستعراض طلبات الحجز (/api/v1/reservation-orders).
 */
export const ordersApi = {
  /**
   * إنشاء طلب حجز جديد من السلة المحفوظة على الخادم مع التحقق من تاريخ الانتهاء والهاتف.
   * المدخلات: { reservation_expires_at, description, phone }.
   * المخرجات: استجابة الخادم بتفاصيل طلب الحجز المنشأ.
   */
  createFromCart: async ({ reservation_expires_at, description = '', phone = '' } = {}) => {
    // تعيين مهلة افتراضية 48 ساعة قادمة إذا لم يُحدد تاريخ انتهاء مسبقاً
    const expiresAt = reservation_expires_at
      ? new Date(reservation_expires_at).toISOString()
      : new Date(Date.now() + 48 * 60 * 60 * 1000).toISOString();

    const payload = {
      reservation_expires_at: expiresAt,
    };

    const trimmedDesc = String(description || '').trim();
    if (trimmedDesc !== '') {
      payload.description = trimmedDesc.slice(0, 500);
    }

    // تنظيف رقم الهاتف من المسافات والشرطات قبل الإرسال للتحقق في Laravel
    const cleanPhone = String(phone || '').replace(/[\s-]+/g, '').trim();
    if (cleanPhone !== '') {
      payload.phone = cleanPhone;
    }

    return apiRequest(ENDPOINTS.orders.create, {
      method: 'POST',
      body: JSON.stringify(payload),
    });
  },

  /**
   * جلب قائمة طلبات الحجز الخاصة بالمشتري الحالي مع دعم التصفية حسب الحالة والترقيم.
   * المدخلات: { page, per_page, status }.
   * المخرجات: قائمة طلبات المشتري المرقّمة.
   */
  listOwn: async ({ page = 1, per_page = 15, status } = {}) => {
    const validStatus = status && ['pending', 'confirmed', 'completed', 'cancelled', 'expired'].includes(status)
      ? status
      : '';
    const query = buildListQueryString({
      page,
      per_page,
      maxPerPage: 50,
      extraParams: { status: validStatus },
    });
    return apiRequest(`${ENDPOINTS.orders.list}${query}`, { method: 'GET' });
  },

  /**
   * جلب تفاصيل طلب حجز محدد يخص المشتري الحالي.
   * المدخلات: id (معرف طلب الحجز).
   * المخرجات: تفاصيل الطلب وعناصره.
   */
  getOwnById: async (id) => {
    return apiRequest(ENDPOINTS.orders.details(id), { method: 'GET' });
  },
};

/**
 * وحدة خدمات سعر الصرف وإعدادات المنصة العامة والإدارية.
 */
export const settingsApi = {
  /**
   * جلب سعر الصرف الرسمي (USD -> YER) وتحويله من وحدة ×10000 إلى القيمة الفعلية.
   * المخرجات: كائن يحتوي على السعر الفعلي والسعر المضروب ومعامل القياس وتاريخ السريان.
   */
  getExchangeRate: async () => {
    const res = await apiRequest(ENDPOINTS.settings.exchangeRate, { method: 'GET' });
    const data = res?.data || {};
    const rateScaled = Number(data.exchange_rate_usd_to_yer);
    const scale = Number(data.scale || EXCHANGE_RATE_SCALE);
    const rate = Number.isFinite(rateScaled) && rateScaled > 0 && Number.isFinite(scale) && scale > 0
      ? rateScaled / scale
      : null;

    return {
      success: Boolean(res?.success),
      rateScaled: Number.isFinite(rateScaled) ? rateScaled : null,
      scale,
      rate,
      effectiveAt: data.effective_at || null,
    };
  },

  /**
   * جلب الإعدادات العامة المتاحة للعرض (سعر الصرف العام).
   * المخرجات: استجابة الخادم للإعدادات العامة.
   */
  getPublic: async () => {
    return apiRequest(ENDPOINTS.settings.public, { method: 'GET' });
  },

  /**
   * تحديث إعدادات المنصة من لوحة المسؤول.
   * المدخلات: payload (قيم الإعدادات المراد تحديثها).
   * المخرجات: استجابة الخادم بتأكيد الحفظ.
   */
  updateAdmin: async (payload = {}) => {
    return apiRequest(ENDPOINTS.settings.admin, {
      method: 'PUT',
      body: JSON.stringify(payload),
    });
  },
};

// القيم المسموح بها لحقل issue_type المطابقة لقواعد StoreSupportTicketRequest.php في Laravel
export const ALLOWED_SUPPORT_ISSUE_TYPES = [
  'technical',
  'account',
  'sensor',
  'farm_management',
  'marketplace',
  'product',
  'reservation_order',
  'other',
];

const MOCK_SUPPORT_TICKETS_KEY = 'agrimarket_mock_support_tickets';

/**
 * تنسيق نص تفاصيل التذكرة (issue_details) ضمن حد 2000 حرف المعتمد في الخادم.
 * المدخلات: { issue_details, name, phone, subject, message }.
 * المخرجات: نص موحد وجاهز للحفظ في جدول support_tickets.
 */
function buildSupportTicketDetails({ issue_details, name, phone, subject, message } = {}) {
  const explicitDetails = String(issue_details || '').trim();
  if (explicitDetails) {
    return explicitDetails.slice(0, 2000);
  }

  const lines = [
    subject ? `الموضوع: ${String(subject).trim()}` : '',
    name ? `المرسل: ${String(name).trim()}` : '',
    phone ? `الهاتف: ${String(phone).trim()}` : '',
    message ? `التفاصيل:\n${String(message).trim()}` : '',
  ].filter(Boolean);

  return lines.join('\n').slice(0, 2000);
}

/**
 * وحدة خدمات تذاكر الدعم والتواصل (/api/v1/support-tickets) مع دعم الوضعين الحي والتجريبي.
 */
export const supportTicketsApi = {
  /**
   * إرسال تذكرة دعم أو استفسار جديد لحفظها في قاعدة البيانات عبر POST /api/v1/support-tickets.
   * المدخلات: payload ({ issue_type, issue_details } أو حقول نموذج التواصل).
   * المخرجات: استجابة الخادم متضمنة بيانات التذكرة المنشأة ورقمها المرجعي (ticket_id).
   */
  createTicket: async (payload = {}) => {
    const rawType = String(payload.issue_type || 'other').trim();
    const issue_type = ALLOWED_SUPPORT_ISSUE_TYPES.includes(rawType) ? rawType : 'other';
    const issue_details = buildSupportTicketDetails(payload);

    if (!issue_details) {
      throw new ApiError('يرجى كتابة تفاصيل الرسالة قبل الإرسال.', 422);
    }

    // في وضع المحاكاة التجريبي تُحفظ التذكرة محلياً مع توليد رقم مرجعي واضح
    if (USE_MOCK_API) {
      let existing = [];
      try {
        const rawStored = localStorage.getItem(MOCK_SUPPORT_TICKETS_KEY);
        existing = rawStored ? JSON.parse(rawStored) : [];
        if (!Array.isArray(existing)) existing = [];
      } catch (storageError) {
        console.warn('تعذر قراءة التذاكر المحلية التجريبية:', storageError);
        existing = [];
      }

      const nextTicket = {
        ticket_id: Date.now(),
        issue_type,
        issue_details,
        ticket_status: 'open',
        created_at: new Date().toISOString(),
      };

      try {
        localStorage.setItem(MOCK_SUPPORT_TICKETS_KEY, JSON.stringify([nextTicket, ...existing]));
      } catch (saveError) {
        console.warn('تعذر حفظ التذكرة التجريبية محلياً:', saveError);
      }

      return { success: true, data: nextTicket };
    }

    return apiRequest(ENDPOINTS.supportTickets.create, {
      method: 'POST',
      body: JSON.stringify({ issue_type, issue_details }),
    });
  },

  /**
   * جلب تذاكر الدعم الخاصة بالمستخدم المسجّل حالياً عبر GET /api/v1/support-tickets.
   * المدخلات: لا يوجد.
   * المخرجات: استجابة تحتوي مصفوفة التذاكر في الحقل data.
   */
  getMyTickets: async () => {
    if (USE_MOCK_API) {
      try {
        const rawStored = localStorage.getItem(MOCK_SUPPORT_TICKETS_KEY);
        const parsed = rawStored ? JSON.parse(rawStored) : [];
        return { success: true, data: Array.isArray(parsed) ? parsed : [] };
      } catch (storageError) {
        console.warn('تعذر قراءة سجل التذاكر المحلية:', storageError);
        return { success: true, data: [] };
      }
    }

    return apiRequest(ENDPOINTS.supportTickets.list, { method: 'GET' });
  },
};
