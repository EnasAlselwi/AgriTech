// عنوان الخادم الأساسي مع قيمة افتراضية لسيرفر Laravel المحلي
const API_BASE_URL = (import.meta.env.VITE_API_BASE_URL || 'http://127.0.0.1:8000/api/v1').replace(/\/+$/, '');

// استخراج أصل الخادم لحل مسارات الصور المحلية في Laravel (/storage/...)
const API_ORIGIN = (() => {
  try {
    return new URL(API_BASE_URL).origin;
  } catch {
    return 'http://127.0.0.1:8000';
  }
})();

// التحقق من تفعيل وضع المحاكاة التجريبية (الافتراضي هو true ما لم يُحدد false صراحة في .env)
export const USE_MOCK_API = import.meta.env.VITE_USE_MOCK_API !== 'false';

// ثوابت التحويل الرقمية المطابقة لـ Laravel (Product::QUANTITY_SCALE, MONEY_SCALE, ExchangeRateService::RATE_SCALE)
export const QUANTITY_SCALE = 1000;
export const MONEY_SCALE = 100;
export const EXCHANGE_RATE_SCALE = 10000;

// مفتاح تخزين توكن التوثيق Sanctum في التخزين المحلي (لا يُخزَّن Firebase ID Token أبداً هنا)
const AUTH_TOKEN_KEY = 'agritech_auth_token';

// كائن مسارات واجهة برمجة التطبيقات الموحد المطابق لـ routes/api.php و AgriTech_API_v2.0.0.yaml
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
};

// دوال تحويل الكميات المطابقة لـ Product::QUANTITY_SCALE = 1000
export function toScaledQuantity(quantity) {
  const num = Number(quantity);
  if (!Number.isFinite(num) || num <= 0) return 0;
  return Math.round(num * QUANTITY_SCALE);
}

export function fromScaledQuantity(raw) {
  if (raw === null || raw === undefined || raw === '') return 0;
  const num = Number(raw);
  if (!Number.isFinite(num) || num <= 0) return 0;
  return num / QUANTITY_SCALE;
}

export function formatQuantity(quantity) {
  const num = Number(quantity);
  if (!Number.isFinite(num) || num <= 0) return '0';
  return num.toFixed(3).replace(/0+$/, '').replace(/\.$/, '');
}

// تحويل قيمة النص التصنيفي (مثل processing_method) إلى مفتاح فلترة نظيف بدون اختراع فئات غير موجودة
export function normalizeClassificationKey(value) {
  const raw = String(value || '').trim();
  if (!raw) return null;
  return raw.toLowerCase();
}

// حل مسارات الصور النسبية المخزنة في Laravel storage/app/public
export function resolveMediaUrl(rawPath) {
  const path = String(rawPath || '').trim();
  if (!path) return '/images/coffee-1.jpg';
  if (path.startsWith('http://') || path.startsWith('https://')) return path;
  if (path.startsWith('/storage/')) return `${API_ORIGIN}${path}`;
  if (path.startsWith('storage/')) return `${API_ORIGIN}/${path}`;
  return path;
}

// إدارة رمز المصادقة Sanctum في التخزين المحلي
export const tokenStorage = {
  getToken: () => {
    try {
      return localStorage.getItem(AUTH_TOKEN_KEY) || null;
    } catch {
      return null;
    }
  },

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

  removeToken: () => {
    try {
      localStorage.removeItem(AUTH_TOKEN_KEY);
    } catch (error) {
      console.warn('تعذر حذف رمز التوثيق محلياً:', error);
    }
  },
};

// فئة مخصصة وموحدة لتمثيل أخطاء الـ API واستخراج تفاصيل التحقق
export class ApiError extends Error {
  constructor(message, status = 500, errors = null, data = null) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.errors = errors;
    this.data = data;
  }
}

// دالة تنفيذ طلبات HTTP الموحدة باستخدام fetch الأصلي
export async function apiRequest(endpoint, options = {}) {
  const url = endpoint.startsWith('http://') || endpoint.startsWith('https://')
    ? endpoint
    : `${API_BASE_URL}${endpoint.startsWith('/') ? '' : '/'}${endpoint}`;

  const token = tokenStorage.getToken();

  const headers = {
    Accept: 'application/json',
    'Content-Type': 'application/json; charset=utf-8',
    ...(token ? { Authorization: `Bearer ${token}` } : {}),
    ...(options.headers || {}),
  };

  const config = {
    ...options,
    headers,
  };

  try {
    const response = await fetch(url, config);

    if (response.status === 204) {
      return { success: true };
    }

    let jsonResult = null;
    const text = await response.text();
    if (text && text.trim().length > 0) {
      try {
        jsonResult = JSON.parse(text);
      } catch {
        jsonResult = { message: text };
      }
    } else {
      jsonResult = { success: response.ok };
    }

    if (response.ok) {
      return jsonResult;
    }

    const isLoginEndpoint = url.endsWith(ENDPOINTS.auth.login) || url.endsWith(ENDPOINTS.auth.social);
    if (response.status === 401) {
      tokenStorage.removeToken();
      if (!isLoginEndpoint && typeof window !== 'undefined') {
        window.dispatchEvent(new CustomEvent('agritech:unauthorized'));
      }
    }

    let errorMessage = jsonResult?.message || `خطأ في الاتصال بالخادم (${response.status})`;
    const fieldErrors = jsonResult?.errors || null;

    if (response.status === 422 && fieldErrors && typeof fieldErrors === 'object') {
      const firstErrorList = Object.values(fieldErrors).flat();
      if (firstErrorList.length > 0) {
        errorMessage = firstErrorList[0];
      }
    } else if (response.status === 401) {
      errorMessage = jsonResult?.message || (isLoginEndpoint
        ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'
        : 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مجدداً.');
    } else if (response.status === 403) {
      errorMessage = jsonResult?.message || 'ليس لديك الصلاحية الكافية لإتمام هذا الإجراء.';
    } else if (response.status === 404) {
      errorMessage = jsonResult?.message || 'العنصر المطلوب غير موجود على الخادم.';
    } else if (response.status === 409) {
      errorMessage = jsonResult?.message || 'البيانات المدخلة مسجلة مسبقاً في النظام.';
    } else if (response.status >= 500) {
      errorMessage = jsonResult?.message || 'حدث خطأ في خادم النظام، يرجى المحاولة لاحقاً.';
    }

    throw new ApiError(errorMessage, response.status, fieldErrors, jsonResult);
  } catch (error) {
    if (error instanceof ApiError) {
      throw error;
    }
    throw new ApiError(
      'تعذر الاتصال بخادم المنصة. يرجى التأكد من تشغيل خادم Laravel المحلي أو اتصال الإنترنت.',
      0,
      null,
      null
    );
  }
}

// استخراج الأسعار المزدوجة (USD و YER) بدقة من بنية ExchangeRateService::displayPrices()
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

// دالة مطابقة بيانات المنتج من بنية Laravel (Scaled Integers + display_prices + processing_method) مع واجهة المتجر
export function formatApiProduct(p) {
  if (!p) return null;

  const isLaravelProduct = p.product_id !== undefined || p.display_prices !== undefined;
  const rawImages = p.images || p.product_images || [];
  const rawPrimaryImg = (Array.isArray(rawImages) && rawImages.find((img) => img.is_primary)?.image_url)
    || (Array.isArray(rawImages) && rawImages[0]?.image_url)
    || (Array.isArray(rawImages) && rawImages[0]?.url)
    || p.image_url
    || '/images/coffee-1.jpg';
  const primaryImg = resolveMediaUrl(rawPrimaryImg);

  // التصنيف الفعلي القادم من الخادم فقط (لا نختلق 'roasted' للمنتجات غير المصنفة)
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
    // الحفاظ على السعر الأصلي والعملة الأصلية (USD أو YER) + السعرين المحولين من الخادم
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

// دالة مطابقة عنصر السلة القادم من Laravel GET /api/v1/cart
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

// دالة مطابقة بيانات طلب الحجز القادم من Laravel (ReservationOrder: reservation_order_id, details, display_totals)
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

// وحدة خدمات المصادقة والمستخدمين (Auth API - مطابقة لـ Laravel /api/v1/auth/*)
export const authApi = {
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

  socialLogin: async ({ provider, id_token }) => {
    return apiRequest(ENDPOINTS.auth.social, {
      method: 'POST',
      body: JSON.stringify({
        provider: String(provider || '').toLowerCase(),
        id_token,
      }),
    });
  },

  logout: async () => {
    try {
      await apiRequest(ENDPOINTS.auth.logout, { method: 'POST' });
    } finally {
      tokenStorage.removeToken();
    }
  },

  getCurrentUser: async () => {
    return apiRequest(ENDPOINTS.auth.me, { method: 'GET' });
  },
};

// وحدة البيانات المرجعية ثنائية اللغة من قاعدة البيانات
export const referenceDataApi = {
  getAll: async () => apiRequest(ENDPOINTS.referenceData.all, { method: 'GET' }),
  getGovernorates: async () => apiRequest(ENDPOINTS.referenceData.governorates, { method: 'GET' }),
  getDistricts: async (governorateId) => apiRequest(ENDPOINTS.referenceData.districtsByGovernorate(governorateId), { method: 'GET' }),
  getCropCategories: async () => apiRequest(ENDPOINTS.referenceData.cropCategories, { method: 'GET' }),
  getCrops: async () => apiRequest(ENDPOINTS.referenceData.crops, { method: 'GET' }),
  getVarieties: async (cropId) => apiRequest(ENDPOINTS.referenceData.varietiesByCrop(cropId), { method: 'GET' }),
};

// وحدة خدمات استعراض المنتجات والمحاصيل (Products API)
export const productsApi = {
  list: async ({ page = 1, per_page = 12, search, sort } = {}) => {
    const safePage = Math.max(1, Number(page) || 1);
    const safePerPage = Math.min(Math.max(1, Number(per_page) || 12), 50);
    const params = new URLSearchParams();

    params.append('page', String(safePage));
    params.append('per_page', String(safePerPage));

    if (search && String(search).trim() !== '') {
      params.append('search', String(search).trim().slice(0, 100));
    }

    if (sort && ['newest', 'price_asc', 'price_desc'].includes(sort)) {
      params.append('sort', sort);
    }

    const query = params.toString() ? `?${params.toString()}` : '';
    return apiRequest(`${ENDPOINTS.products.list}${query}`, { method: 'GET' });
  },

  getById: async (id) => {
    return apiRequest(ENDPOINTS.products.details(id), { method: 'GET' });
  },

  submitReview: async (productId, { order_detail_id, rating, comment }) => {
    return apiRequest(ENDPOINTS.products.reviews(productId), {
      method: 'POST',
      body: JSON.stringify({ order_detail_id, rating, comment }),
    });
  },
};

// وحدة خدمات السلة المرتبطة بـ Laravel (CartController: quantity scaled ×1000)
export const cartApi = {
  get: async () => apiRequest(ENDPOINTS.cart.get, { method: 'GET' }),

  addItem: async ({ product_id, quantity }) => apiRequest(ENDPOINTS.cart.addItem, {
    method: 'POST',
    body: JSON.stringify({
      product_id: Number(product_id),
      quantity: Math.max(1, toScaledQuantity(quantity)),
    }),
  }),

  updateItem: async (cartItemId, quantity) => apiRequest(ENDPOINTS.cart.updateItem(cartItemId), {
    method: 'PATCH',
    body: JSON.stringify({
      quantity: Math.max(1, toScaledQuantity(quantity)),
    }),
  }),

  removeItem: async (cartItemId) => apiRequest(ENDPOINTS.cart.removeItem(cartItemId), {
    method: 'DELETE',
  }),

  clear: async () => apiRequest(ENDPOINTS.cart.clear, {
    method: 'DELETE',
  }),
};

// وحدة خدمات إنشاء واستعراض طلبات الحجز (ReservationOrderController + CreateReservationOrderRequest)
export const ordersApi = {
  // إنشاء طلب حجز من السلة المحفوظة على الخادم (POST /api/v1/reservation-orders)
  createFromCart: async ({ reservation_expires_at, description = '', phone = '' } = {}) => {
    // CreateReservationOrderRequest يتطلب reservation_expires_at (تاريخ مستقبلي صالح)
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

    const cleanPhone = String(phone || '').replace(/[\s\-]+/g, '').trim();
    if (cleanPhone !== '') {
      payload.phone = cleanPhone;
    }

    return apiRequest(ENDPOINTS.orders.create, {
      method: 'POST',
      body: JSON.stringify(payload),
    });
  },

  listOwn: async ({ page = 1, per_page = 15, status } = {}) => {
    const safePage = Math.max(1, Number(page) || 1);
    const safePerPage = Math.min(Math.max(1, Number(per_page) || 15), 50);
    const params = new URLSearchParams();

    params.append('page', String(safePage));
    params.append('per_page', String(safePerPage));

    if (status && ['pending', 'confirmed', 'completed', 'cancelled', 'expired'].includes(status)) {
      params.append('status', status);
    }

    const query = params.toString() ? `?${params.toString()}` : '';
    return apiRequest(`${ENDPOINTS.orders.list}${query}`, { method: 'GET' });
  },

  getOwnById: async (id) => {
    return apiRequest(ENDPOINTS.orders.details(id), { method: 'GET' });
  },
};

// وحدة خدمات سعر الصرف وإعدادات المنصة (ExchangeRateController: GET /api/v1/settings/exchange-rate)
export const settingsApi = {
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

  getPublic: async () => {
    return apiRequest(ENDPOINTS.settings.public, { method: 'GET' });
  },

  updateAdmin: async (payload = {}) => {
    return apiRequest(ENDPOINTS.settings.admin, {
      method: 'PUT',
      body: JSON.stringify(payload),
    });
  },
};
