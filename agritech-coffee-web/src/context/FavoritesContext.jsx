// ملف سياق المفضلة: يدير حالة المحاصيل المحفوظة للمستخدم أو الزائر مع حفظها في localStorage
import { createContext, useContext, useState, useMemo, useCallback, useEffect } from 'react';
import { useAuth } from './AuthContext';

const FavoritesContext = createContext(null);

const FAVORITES_STORAGE_PREFIX = 'agrimarket_favorites_';
const DEFAULT_GUEST_KEY = `${FAVORITES_STORAGE_PREFIX}guest`;

// استخراج معرّف المحصول الموحّد بصيغة نصية من كائن المنتج أو المعرّف المباشر
// المدخلات: productOrId (كائن محصول أو رقم/نص) | المخرجات: معرّف نصي أو سلسلة فارغة
function resolveProductId(productOrId) {
  if (productOrId === null || productOrId === undefined) {
    return '';
  }

  if (typeof productOrId === 'object') {
    const rawId = productOrId.product_id ?? productOrId.id;
    return rawId !== null && rawId !== undefined ? String(rawId) : '';
  }

  return String(productOrId);
}

// بناء مفتاح التخزين المحلي المرتبط بمعرّف المستخدم المسجّل أو الزائر (guest)
// المدخلات: user (كائن المستخدم الحالي أو null) | المخرجات: نص مفتاح التخزين المحلي
function getFavoritesStorageKey(user) {
  const userId = user?.id ?? user?.user_id;
  if (userId !== null && userId !== undefined && String(userId).trim() !== '') {
    return `${FAVORITES_STORAGE_PREFIX}${String(userId).trim()}`;
  }
  return DEFAULT_GUEST_KEY;
}

// تطبيع بيانات المحصول المحفوظ لضمان ثبات الحقول اللازمة للعرض وإضافته للسلة لاحقاً
// المدخلات: product (كائن المحصول) | المخرجات: كائن محصول منظّم أو null عند عدم صلاحية المعرّف
function normalizeFavoriteProduct(product) {
  const normalizedId = resolveProductId(product);
  if (!normalizedId || typeof product !== 'object') {
    return null;
  }

  return {
    ...product,
    id: product.id ?? product.product_id ?? normalizedId,
    product_id: product.product_id ?? product.id ?? normalizedId,
  };
}

// قراءة قائمة المحاصيل المفضلة من التخزين المحلي بأمان مع التحقق من بنية المصفوفة
// المدخلات: storageKey (مفتاح التخزين) | المخرجات: مصفوفة المحاصيل المحفوظة
function readFavoritesFromStorage(storageKey) {
  try {
    const rawValue = localStorage.getItem(storageKey);
    if (!rawValue) {
      return [];
    }

    const parsed = JSON.parse(rawValue);
    if (!Array.isArray(parsed)) {
      return [];
    }

    // تصفية العناصر التالفة لضمان سلامة واجهة العرض
    return parsed.map(normalizeFavoriteProduct).filter(Boolean);
  } catch (error) {
    console.warn('تعذر قراءة قائمة المفضلة من التخزين المحلي:', error);
    return [];
  }
}

// حفظ قائمة المحاصيل المفضلة في التخزين المحلي مع معالجة أخطاء التخزين صراحةً
// المدخلات: storageKey (مفتاح التخزين), items (مصفوفة المحاصيل) | المخرجات: لا يوجد
function writeFavoritesToStorage(storageKey, items) {
  try {
    localStorage.setItem(storageKey, JSON.stringify(items));
  } catch (error) {
    console.warn('تعذر حفظ قائمة المفضلة في التخزين المحلي:', error);
  }
}

// مزوّد سياق المفضلة: يتيح الإضافة والإزالة والتبديل والتحقق وعدّ المحاصيل المحفوظة لكل مستخدم
// المدخلات: { children } | المخرجات: مكوّن Provider يغلّف شجرة التطبيق
export function FavoritesProvider({ children }) {
  const { user } = useAuth();
  const activeStorageKey = useMemo(() => getFavoritesStorageKey(user), [user]);

  // تخزين القوائم مفهرسة بمفتاح المستخدم لتجنّب استدعاء setState متزامن داخل useEffect عند تبدّل الحساب
  const [favoritesByKey, setFavoritesByKey] = useState(() => ({
    [activeStorageKey]: readFavoritesFromStorage(activeStorageKey),
  }));

  // القائمة النشطة للمستخدم الحالي أو الزائر، تُقرأ مباشرة من localStorage إذا لم تكن محمّلة بالذاكرة
  const favorites = useMemo(() => {
    if (Object.prototype.hasOwnProperty.call(favoritesByKey, activeStorageKey)) {
      return favoritesByKey[activeStorageKey];
    }
    return readFavoritesFromStorage(activeStorageKey);
  }, [favoritesByKey, activeStorageKey]);

  // مزامنة القائمة المعدّلة للمستخدم الحالي مع localStorage عند تغيّرها
  useEffect(() => {
    if (Object.prototype.hasOwnProperty.call(favoritesByKey, activeStorageKey)) {
      writeFavoritesToStorage(activeStorageKey, favoritesByKey[activeStorageKey]);
    }
  }, [favoritesByKey, activeStorageKey]);

  // التحقق مما إذا كان المحصول محفوظاً في المفضلة
  // المدخلات: productOrId (كائن محصول أو معرّفه) | المخرجات: boolean
  const isFavorite = useCallback(
    (productOrId) => {
      const targetId = resolveProductId(productOrId);
      if (!targetId) {
        return false;
      }
      return favorites.some((item) => resolveProductId(item) === targetId);
    },
    [favorites]
  );

  // إضافة محصول إلى المفضلة دون تكرار
  // المدخلات: product (كائن المحصول) | المخرجات: لا يوجد
  const addFavorite = useCallback(
    (product) => {
      const normalized = normalizeFavoriteProduct(product);
      if (!normalized) {
        return;
      }

      const targetId = resolveProductId(normalized);
      setFavoritesByKey((prev) => {
        const currentList = Object.prototype.hasOwnProperty.call(prev, activeStorageKey)
          ? prev[activeStorageKey]
          : readFavoritesFromStorage(activeStorageKey);

        if (currentList.some((item) => resolveProductId(item) === targetId)) {
          return prev;
        }

        return {
          ...prev,
          [activeStorageKey]: [normalized, ...currentList],
        };
      });
    },
    [activeStorageKey]
  );

  // إزالة محصول من المفضلة بالاعتماد على كائنه أو معرّفه
  // المدخلات: productOrId (كائن محصول أو معرّف) | المخرجات: لا يوجد
  const removeFavorite = useCallback(
    (productOrId) => {
      const targetId = resolveProductId(productOrId);
      if (!targetId) {
        return;
      }

      setFavoritesByKey((prev) => {
        const currentList = Object.prototype.hasOwnProperty.call(prev, activeStorageKey)
          ? prev[activeStorageKey]
          : readFavoritesFromStorage(activeStorageKey);

        const filteredList = currentList.filter((item) => resolveProductId(item) !== targetId);
        return {
          ...prev,
          [activeStorageKey]: filteredList,
        };
      });
    },
    [activeStorageKey]
  );

  // تبديل حالة المفضلة لمحصول (إضافة إذا لم يكن محفوظاً أو إزالة إذا كان محفوظاً)
  // المدخلات: product (كائن المحصول) | المخرجات: لا يوجد
  const toggleFavorite = useCallback(
    (product) => {
      const normalized = normalizeFavoriteProduct(product);
      if (!normalized) {
        return;
      }

      const targetId = resolveProductId(normalized);
      setFavoritesByKey((prev) => {
        const currentList = Object.prototype.hasOwnProperty.call(prev, activeStorageKey)
          ? prev[activeStorageKey]
          : readFavoritesFromStorage(activeStorageKey);

        const exists = currentList.some((item) => resolveProductId(item) === targetId);
        const nextList = exists
          ? currentList.filter((item) => resolveProductId(item) !== targetId)
          : [normalized, ...currentList];

        return {
          ...prev,
          [activeStorageKey]: nextList,
        };
      });
    },
    [activeStorageKey]
  );

  // تفريغ قائمة المفضلة الحالية للمستخدم النشط
  // المدخلات: لا يوجد | المخرجات: لا يوجد
  const clearFavorites = useCallback(() => {
    setFavoritesByKey((prev) => ({
      ...prev,
      [activeStorageKey]: [],
    }));
  }, [activeStorageKey]);

  const favoritesCount = favorites.length;

  return (
    <FavoritesContext.Provider
      value={{
        favorites,
        favoritesCount,
        isFavorite,
        addFavorite,
        removeFavorite,
        toggleFavorite,
        clearFavorites,
      }}
    >
      {children}
    </FavoritesContext.Provider>
  );
}

// خطاف الوصول إلى سياق المفضلة مع التحقق من وجوده داخل FavoritesProvider
// المدخلات: لا يوجد | المخرجات: كائن حالة ودوال المفضلة
export function useFavorites() {
  const context = useContext(FavoritesContext);
  if (!context) {
    throw new Error('useFavorites must be used within a FavoritesProvider');
  }
  return context;
}
