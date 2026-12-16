import { useState, useMemo } from 'react';
import { useSearchParams } from 'react-router-dom';
import { motion, AnimatePresence } from 'framer-motion';
import { PackageSearch, RotateCcw, Store } from 'lucide-react';
import CategoryFilters from '../components/home/CategoryFilters';
import ProductCard from '../components/home/ProductCard';
import ProductModal from '../components/modals/ProductModal';
import { useCart } from '../context/CartContext';
import { useFavorites } from '../context/FavoritesContext';
import { useSettings } from '../context/SettingsContext';

import { normalizeClassificationKey } from '../services/api';

// صفحة المتجر والمحاصيل الكاملة مع البحث الفوري والفلترة والترتيب وشبكة المنتجات
export default function StorePage({
  products = [],
  categories = [{ id: 'all', name: 'الكل', name_en: 'All' }],
  productsLoading = false,
  productsError = '',
  onRetryProducts = () => {},
  onWhatsAppOrder = () => {},
}) {
  const { addToCart } = useCart();
  const { isFavorite, favoritesCount } = useFavorites();
  const { t, isEnglish } = useSettings();
  const [searchParams, setSearchParams] = useSearchParams();

  // قراءة الفئة المحددة مباشرة من معاملات الرابط
  const selectedCategory = searchParams.get('category') || 'all';

  // حالة المحصول المحدد لفتح تفاصيله في النافذة المنبثقة
  const [selectedProduct, setSelectedProduct] = useState(null);

  // حالات البحث الفوري والترتيب والتصفية بالمفضلة
  const [searchQuery, setSearchQuery] = useState('');
  const [sortBy, setSortBy] = useState('featured');
  const [favoritesOnly, setFavoritesOnly] = useState(false);

  // تحديث الفئة ومزامنتها مع عنوان الرابط
  const handleSelectCategory = (categoryId) => {
    if (categoryId === 'all') {
      setSearchParams({}, { replace: true });
    } else {
      setSearchParams({ category: categoryId }, { replace: true });
    }
  };

  // التحقق الصريح مما إذا كانت الفئة المختارة في الرابط مدعومة ضمن التصنيفات الفعلية للخادم
  const supportedCategoryIds = useMemo(
    () => new Set((Array.isArray(categories) ? categories : []).map((c) => c.id)),
    [categories]
  );
  const normalizedSelectedCategory = selectedCategory === 'all'
    ? 'all'
    : (normalizeClassificationKey(selectedCategory) || 'all');
  const isUnsupportedCategory =
    normalizedSelectedCategory !== 'all' && !supportedCategoryIds.has(normalizedSelectedCategory);

  // تصفية المحاصيل وفقاً للتصنيف الفعلي القادم من الخادم وكلمة البحث والترتيب
  const filteredProducts = useMemo(() => {
    let result = products;

    // 1. التصفية حسب التصنيف الفعلي (لا تعرض منتجات غير مطابقة لفئة غير مدعومة)
    if (normalizedSelectedCategory !== 'all') {
      if (isUnsupportedCategory) {
        return [];
      }
      result = result.filter(
        (product) => normalizeClassificationKey(product.category) === normalizedSelectedCategory
      );
    }

    // 1.5. التصفية حسب المحاصيل المحفوظة في المفضلة عند تفعيل الخيار
    if (favoritesOnly) {
      result = result.filter((product) => isFavorite(product));
    }

    // 2. التصفية المباشرة بكلمة البحث
    if (searchQuery.trim()) {
      const q = searchQuery.trim().toLowerCase();
      result = result.filter((p) => {
        const nameMatch = (p.name && p.name.toLowerCase().includes(q)) || (p.name_en && p.name_en.toLowerCase().includes(q));
        const originMatch = (p.origin && p.origin.toLowerCase().includes(q)) || (p.origin_en && p.origin_en.toLowerCase().includes(q));
        const descMatch = (p.description && p.description.toLowerCase().includes(q)) || (p.description_en && p.description_en.toLowerCase().includes(q));
        const roastMatch = (p.roast_level && p.roast_level.toLowerCase().includes(q)) || (p.roast_level_en && p.roast_level_en.toLowerCase().includes(q));
        const farmerMatch = (p.farmer_name && p.farmer_name.toLowerCase().includes(q)) || (p.farmer_name_en && p.farmer_name_en.toLowerCase().includes(q));
        const badgeMatch = (p.badge && p.badge.toLowerCase().includes(q)) || (p.badge_en && p.badge_en.toLowerCase().includes(q));
        const subtitleMatch = (p.subtitle && p.subtitle.toLowerCase().includes(q)) || (p.subtitle_en && p.subtitle_en.toLowerCase().includes(q));
        return nameMatch || originMatch || descMatch || roastMatch || farmerMatch || badgeMatch || subtitleMatch;
      });
    }

    // 3. ترتيب المنتجات حسب الخيار المختار
    if (sortBy === 'price-asc') {
      result = [...result].sort((a, b) => a.price - b.price);
    } else if (sortBy === 'price-desc') {
      result = [...result].sort((a, b) => b.price - a.price);
    }

    return result;
  }, [products, normalizedSelectedCategory, isUnsupportedCategory, favoritesOnly, isFavorite, searchQuery, sortBy]);

  // دالة إعادة ضبط جميع الفلاتر والبحث والترتيب
  const handleResetFilters = () => {
    handleSelectCategory('all');
    setSearchQuery('');
    setSortBy('featured');
    setFavoritesOnly(false);
  };

  // دالة الإضافة للطلب من داخل النافذة المنبثقة مع تسجيل كامل الخيارات المحددة
  const handleModalAddToCart = (product, quantity, options = {}) => {
    addToCart(product, quantity, options);
    setSelectedProduct(null);
  };

  // دالة طلب حجز المحصول من داخل النافذة المنبثقة
  const handleModalReserve = (product, quantity = 1, options = {}) => {
    const unitPrice = options.unitPrice || options.selectedVariant?.price || product.price;
    const variantText = options.selectedVariant ? ` (${options.selectedVariant.label})` : '';
    const customName = `${product.name}${variantText}`;

    onWhatsAppOrder({
      ...product,
      name: customName,
      price: unitPrice,
      quantity,
      notes: options.notes || null,
    });
    setSelectedProduct(null);
  };

  return (
    <div className="w-full py-space-lg bg-transparent min-h-[70vh]">
      <div className="max-w-7xl mx-auto px-margin space-y-space-lg">
        {/* ترويسة صفحة المتجر والمحاصيل */}
        <div className="flex flex-col gap-2 text-start">
          <div className="inline-flex items-center gap-1.5 self-start px-3 py-1 rounded-full bg-[#E9F2E4] dark:bg-[#31691D]/20 text-[#31691D] dark:text-[#7BC662] border border-[#31691D]/20 dark:border-[#7BC662]/30 text-xs font-bold">
            <Store className="w-3.5 h-3.5" />
            <span>{t('navbar.crops')}</span>
          </div>
          <h1 className="font-headline-lg text-2xl sm:text-3xl font-extrabold text-[#1A2B15] dark:text-white tracking-tight">
            {isEnglish ? 'Yemeni Specialty Coffee Store' : 'متجر محاصيل البن اليمني المختص'}
          </h1>
          <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-300 max-w-2xl leading-relaxed">
            {isEnglish
              ? 'Browse verified Yemeni coffee lots directly from highland terraces with instant filtering, search, and direct WhatsApp ordering.'
              : 'تصفح محاصيل البن اليمني الموثقة مباشرة من المدرجات الجبلية مع إمكانية البحث والفلترة والطلب المباشر.'}
          </p>
        </div>

        {/* شريط الفلاتر والبحث والترتيب التفاعلي */}
        <CategoryFilters
          selectedCategory={selectedCategory}
          onSelectCategory={handleSelectCategory}
          categories={categories}
          productsCount={filteredProducts.length}
          searchQuery={searchQuery}
          onSearchChange={setSearchQuery}
          sortBy={sortBy}
          onSortChange={setSortBy}
          onResetFilters={handleResetFilters}
          showFavoritesFilter
          favoritesOnly={favoritesOnly}
          onToggleFavoritesOnly={() => setFavoritesOnly((prev) => !prev)}
          favoritesCount={favoritesCount}
        />

        {/* شبكة المنتجات المتجاوبة مع حالات التحميل والخطأ والفراغ */}
        {productsLoading && products.length === 0 ? (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-space-lg">
            {[0, 1, 2, 3].map((slot) => (
              <div
                key={slot}
                className="h-80 rounded-2xl bg-[#F9FBF7] dark:bg-[#191F1A] border border-primary/15 animate-pulse"
              />
            ))}
          </div>
        ) : productsError && products.length === 0 ? (
          <div className="py-14 px-6 text-center flex flex-col items-center justify-center space-y-4 bg-[#F9FBF7] dark:bg-[#191F1A] rounded-2xl border border-red-200 dark:border-red-900/40 shadow-sm">
            <p className="font-headline-sm text-base text-red-700 dark:text-red-300 font-bold">
              {productsError}
            </p>
            <button
              type="button"
              onClick={onRetryProducts}
              className="inline-flex items-center gap-2 px-5 py-2.5 rounded-xl bg-primary text-white hover:bg-[#255215] font-bold text-xs sm:text-sm transition-all cursor-pointer shadow-sm"
            >
              <RotateCcw className="w-4 h-4" />
              <span>{isEnglish ? 'Retry' : 'إعادة المحاولة'}</span>
            </button>
          </div>
        ) : (
          <motion.div layout className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-space-lg">
            <AnimatePresence mode="popLayout">
              {filteredProducts.map((product, index) => (
                <motion.div
                  key={product.id}
                  layout
                  initial={{ opacity: 0, y: 18, scale: 0.98 }}
                  animate={{ opacity: 1, y: 0, scale: 1 }}
                  exit={{ opacity: 0, scale: 0.96 }}
                  transition={{
                    duration: 0.35,
                    delay: (index % 4) * 0.05,
                    ease: [0.22, 1, 0.36, 1],
                  }}
                >
                  <ProductCard
                    product={product}
                    index={index}
                    onClick={() => setSelectedProduct(product)}
                    onAddToCart={(p) => addToCart(p, 1)}
                    onWhatsAppOrder={onWhatsAppOrder}
                  />
                </motion.div>
              ))}
            </AnimatePresence>
          </motion.div>
        )}

        {/* رسالة توضيحية في حال عدم وجود منتجات مطابقة أو اختيار فئة غير مدعومة */}
        {!productsLoading && !productsError && filteredProducts.length === 0 && (
          <div className="py-14 px-6 text-center flex flex-col items-center justify-center space-y-4 bg-[#F9FBF7] dark:bg-[#191F1A] rounded-2xl border border-primary/15 dark:border-[#7BC662]/15 shadow-sm">
            <div className="w-16 h-16 rounded-2xl bg-primary-container dark:bg-[#232b24] flex items-center justify-center text-primary dark:text-[#7BC662]">
              <PackageSearch className="w-8 h-8" />
            </div>
            <div className="space-y-1">
              <p className="font-headline-sm text-lg text-on-surface font-bold">
                {isUnsupportedCategory
                  ? (isEnglish ? 'This category filter is not currently available' : 'تصنيف التصفية المختار غير متاح حالياً')
                  : t('filters.noMatchingResults')}
              </p>
              <p className="text-xs sm:text-sm text-on-surface-variant dark:text-gray-400 max-w-md">
                {isUnsupportedCategory
                  ? (isEnglish
                      ? 'No approved products currently match this category. Reset filters to view all approved products.'
                      : 'لا توجد محاصيل معتمدة مطابقة لهذا التصنيف حالياً. أعد ضبط الفلاتر لعرض جميع المحاصيل المعتمدة.')
                  : t('filters.tryResetting')}
              </p>
            </div>
            <button
              type="button"
              onClick={handleResetFilters}
              className="inline-flex items-center gap-2 px-5 py-2.5 rounded-xl bg-primary text-white hover:bg-[#255215] font-bold text-xs sm:text-sm transition-all cursor-pointer shadow-sm"
            >
              <RotateCcw className="w-4 h-4" />
              <span>{t('filters.resetFilters')}</span>
            </button>
          </div>
        )}
      </div>

      {/* نافذة تفاصيل المنتج المنبثقة */}
      <ProductModal
        isOpen={Boolean(selectedProduct)}
        product={selectedProduct}
        onClose={() => setSelectedProduct(null)}
        onAddToCart={handleModalAddToCart}
        onReserve={handleModalReserve}
      />
    </div>
  );
}
