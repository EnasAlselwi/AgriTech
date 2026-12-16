import { useState, useEffect } from 'react';
import { createPortal } from 'react-dom';
import { motion, AnimatePresence } from 'framer-motion';
import {
  X,
  ShoppingBag,
  Calendar,
  MapPin,
  Coffee,
  FileText,
  Heart,
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { useFavorites } from '../../context/FavoritesContext';
import { useSettings } from '../../context/SettingsContext';

// مكوّن النافذة المنبثقة المبسطة لعرض تفاصيل المحصول الأساسية وحجزه أو إضافته للطلب
export default function ProductModal({
  product = null,
  isOpen = false,
  onClose = () => {},
  onAddToCart = () => {},
  onReserve = () => {},
}) {
  const { user, requireAuth } = useAuth();
  const { isFavorite, toggleFavorite } = useFavorites();
  const { t, isEnglish, convertUsdToYer, convertYerToUsd, exchangeRateStatus } = useSettings();

  // الاحتفاظ بنسخة المحصول محلياً لتمكين حركات الإغلاق المتناسقة
  const [cachedProduct, setCachedProduct] = useState(product);

  // تحديث المحصول المخزن مباشرة أثناء التصيير عند توفر محصول جديد
  if (product && product !== cachedProduct) {
    setCachedProduct(product);
  }

  // المحصول الفعلي المعتمد للعرض داخل النافذة
  const activeProduct = product || cachedProduct;
  const savedInFavorites = activeProduct ? isFavorite(activeProduct) : false;

  // حالة معرف المحصول المعروض حالياً لضبط الخيارات بدقة
  const [prevProductId, setPrevProductId] = useState(activeProduct?.id);
  const [quantity, setQuantity] = useState(1);
  const [selectedVariant, setSelectedVariant] = useState(activeProduct?.variants?.[0] || null);
  const [notes, setNotes] = useState('');

  // تحديث الخيارات تلقائياً عند تغيير المحصول لتفادي إعادة الرسم المتتالية
  if (activeProduct && activeProduct.id !== prevProductId) {
    setPrevProductId(activeProduct.id);
    setQuantity(1);
    setSelectedVariant(activeProduct?.variants?.[0] || null);
    setNotes('');
  }

  // قفل تمرير الصفحة الخلفية عند فتح النافذة المنبثقة
  useEffect(() => {
    if (isOpen) {
      document.body.style.overflow = 'hidden';
    } else {
      document.body.style.overflow = '';
    }
    return () => {
      document.body.style.overflow = '';
    };
  }, [isOpen]);

  // إغلاق النافذة عند الضغط على زر الهروب في لوحة المفاتيح
  useEffect(() => {
    const handleKeyDown = (e) => {
      if (e.key === 'Escape' && isOpen) {
        onClose();
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isOpen, onClose]);

  // التحقق من وجود بيانات المحصول وملاءمة بيئة المتصفح
  if (!activeProduct || typeof document === 'undefined') return null;

  // استخراج الحقول الأساسية المترجمة للمحصول
  const displayName = isEnglish ? (activeProduct.name_en || activeProduct.name) : activeProduct.name;
  const displayOrigin = isEnglish ? (activeProduct.origin_en || activeProduct.origin) : activeProduct.origin;
  const displayDesc = isEnglish ? (activeProduct.description_en || activeProduct.description) : activeProduct.description;

  // استخراج طريقة المعالجة ودرجة التحميص بدون تكرار
  const processSpec = Array.isArray(activeProduct.specs)
    ? activeProduct.specs.find((spec) => {
        const ar = (spec.label || '').toLowerCase();
        const en = (spec.label_en || '').toLowerCase();
        return ar.includes('المعالجة') || en.includes('process');
      })
    : null;

  const processingText = isEnglish
    ? (activeProduct.processing_en || activeProduct.processing_method_en || processSpec?.value_en || '')
    : (activeProduct.processing || activeProduct.processing_method || processSpec?.value || '');

  const roastText = isEnglish
    ? (activeProduct.roast_level_en || activeProduct.roast_level || '')
    : (activeProduct.roast_level || '');

  // تجميع نص المعالجة والتحميص بشكل مختصر ومتناسق
  const processingItems = [processingText, roastText]
    .map((val) => String(val || '').trim())
    .filter(Boolean)
    .filter((val, idx, arr) => arr.indexOf(val) === idx);
  const displayProcessing = processingItems.join(' • ');

  // احتساب السعر الفعلي بالعملة الأصلية (USD أو YER) والمقابل من بيانات الخادم أو سعر الصرف الحي
  const productCurrency = activeProduct.currency === 'YER' ? 'YER' : 'USD';
  const effectiveUnitPrice = selectedVariant ? Number(selectedVariant.price) : Number(activeProduct.price || 0);
  const totalOriginal = effectiveUnitPrice * quantity;

  const primaryTotalLabel = productCurrency === 'YER'
    ? `${Math.round(totalOriginal).toLocaleString()} ${t('product.yerUnit')}`
    : `$${totalOriginal.toFixed(2)}`;

  const secondaryTotalLabel = (() => {
    if (productCurrency === 'USD') {
      const unitYer = !selectedVariant && activeProduct.price_yer !== null && activeProduct.price_yer !== undefined
        ? Number(activeProduct.price_yer)
        : null;
      const totalYer = unitYer !== null ? Math.round(unitYer * quantity) : convertUsdToYer(totalOriginal);
      if (totalYer !== null) return `(${totalYer.toLocaleString()} ${t('product.yerUnit')})`;
      return exchangeRateStatus === 'loading' ? (isEnglish ? '(Loading rate...)' : '(جاري جلب الصرف...)') : null;
    }
    const unitUsd = !selectedVariant && activeProduct.price_usd !== null && activeProduct.price_usd !== undefined
      ? Number(activeProduct.price_usd)
      : null;
    const totalUsd = unitUsd !== null ? Number((unitUsd * quantity).toFixed(2)) : convertYerToUsd(totalOriginal);
    if (totalUsd !== null) return `($${totalUsd.toFixed(2)})`;
    return exchangeRateStatus === 'loading' ? (isEnglish ? '(Loading rate...)' : '(جاري جلب الصرف...)') : null;
  })();

  // دالة زيادة كمية الحصص
  const handleIncrease = () => {
    setQuantity((prev) => prev + 1);
  };

  // دالة إنقاص كمية الحصص بحد أدنى حصة واحدة
  const handleDecrease = () => {
    setQuantity((prev) => Math.max(1, prev - 1));
  };

  // إرسال تفاصيل المحصول والخيارات المحددة إلى السلة
  const handleAddToCartClick = () => {
    onAddToCart(activeProduct, quantity, {
      selectedVariant,
      notes: notes.trim().slice(0, 1000),
      unitPrice: effectiveUnitPrice,
    });
  };

  // معالجة طلب حجز المحصول مع إغلاق نافذة المنتج أولاً في حال عدم تسجيل الدخول
  const handleReserveClick = () => {
    if (!user) {
      onClose();
      requireAuth(() => {}, t('auth.orderLoginPrompt'));
      return;
    }

    requireAuth(() => {
      onReserve(activeProduct, quantity, {
        selectedVariant,
        notes: notes.trim().slice(0, 1000),
        unitPrice: effectiveUnitPrice,
      });
    }, t('auth.orderLoginPrompt'));
  };

  return createPortal(
    <AnimatePresence>
      {isOpen && (
        <div
          role="dialog"
          aria-modal="true"
          aria-labelledby="modal-product-title"
          className="fixed inset-0 z-[100] flex items-center justify-center p-3 sm:p-6 overflow-y-auto"
        >
          {/* الخلفية الضبابية المعتمة القابلة للنقر للإغلاق */}
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.2 }}
            onClick={onClose}
            className="fixed inset-0 z-[100] bg-black/50 backdrop-blur-md"
          />

          {/* الحاوية الرئيسية للنافذة المنبثقة بأبعاد مريحة ومتوازنة */}
          <motion.div
            initial={{ scale: 0.95, opacity: 0, y: 15 }}
            animate={{ scale: 1, opacity: 1, y: 0 }}
            exit={{ scale: 0.95, opacity: 0, y: 15 }}
            transition={{ duration: 0.25, ease: 'easeOut' }}
            onClick={(e) => e.stopPropagation()}
            className="relative w-full max-w-[820px] bg-white dark:bg-[#122019] rounded-3xl shadow-2xl border border-primary/20 dark:border-emerald-800/50 overflow-hidden text-start my-auto z-[101] max-h-[92vh] flex flex-col"
          >
            {/* زر الإغلاق الدائري العلوي */}
            <button
              type="button"
              onClick={onClose}
              aria-label={t('product.closeModal')}
              className="absolute top-3.5 ltr:right-3.5 rtl:left-3.5 z-20 w-9 h-9 rounded-full bg-white/90 dark:bg-emerald-950/90 hover:bg-surface-container-highest dark:hover:bg-emerald-900 text-on-surface dark:text-emerald-300 flex items-center justify-center transition-all duration-200 shadow-sm hover:scale-105 active:scale-95 cursor-pointer"
            >
              <X className="w-5 h-5" />
            </button>

            {/* محتوى النافذة المقسم إلى عمودين متجاوبين على الحاسوب وعمود واحد على الجوال */}
            <div className="grid grid-cols-1 md:grid-cols-12 overflow-y-auto">
              {/* العمود الأول: صورة المنتج وشارة المنطقة الزراعية */}
              <div className="md:col-span-5 bg-surface-container-low/50 dark:bg-emerald-950/20 p-4 sm:p-6 flex flex-col justify-center border-b md:border-b-0 rtl:md:border-l ltr:md:border-r border-surface-container dark:border-emerald-900/30">
                <div className="relative w-full h-56 sm:h-64 md:h-auto md:aspect-square rounded-2xl overflow-hidden bg-surface-container shadow-sm">
                  <img
                    src={activeProduct.image_url}
                    alt={displayName}
                    className="w-full h-full object-cover"
                  />

                  {/* شارة المنطقة الزراعية فوق الصورة */}
                  {displayOrigin && (
                    <div className="absolute bottom-3 rtl:right-3 ltr:left-3 bg-white/92 dark:bg-[#122019]/92 backdrop-blur-sm text-primary dark:text-[#7BC662] px-3 py-1.5 rounded-xl text-xs font-bold shadow-sm border border-primary/15 dark:border-emerald-500/25 flex items-center gap-1.5">
                      <MapPin className="w-3.5 h-3.5 shrink-0" />
                      <span>{displayOrigin}</span>
                    </div>
                  )}
                </div>
              </div>

              {/* العمود الثاني: التفاصيل الأساسية وخيارات الطلب */}
              <div className="md:col-span-7 p-5 sm:p-6 flex flex-col justify-between gap-4">
                <div className="space-y-3.5">
                  {/* 1. اسم المنتج وزر الحفظ في المفضلة وشارة المنطقة الزراعية */}
                  <div className="space-y-1.5 rtl:pl-8 ltr:pr-8">
                    <div className="flex items-start justify-between gap-2.5">
                      <h2
                        id="modal-product-title"
                        className="font-headline-lg text-xl sm:text-[23px] text-on-surface dark:text-white font-bold leading-snug"
                      >
                        {displayName}
                      </h2>

                      <button
                        type="button"
                        onClick={() => toggleFavorite(activeProduct)}
                        aria-label={
                          savedInFavorites
                            ? (isEnglish ? 'Remove from favorites' : 'إزالة من المفضلة')
                            : (isEnglish ? 'Add to favorites' : 'حفظ في المفضلة')
                        }
                        aria-pressed={savedInFavorites}
                        className={`shrink-0 inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border text-xs font-semibold transition-all cursor-pointer ${
                          savedInFavorites
                            ? 'bg-[#FFF3F1] border-[#C23B2B]/25 text-[#C23B2B] dark:bg-red-950/30 dark:border-red-500/30 dark:text-red-300'
                            : 'bg-[#F4F7F2] border-primary/15 text-[#31691D] hover:bg-[#E9F2E4] dark:bg-[#232b24] dark:border-[#7BC662]/20 dark:text-[#7BC662]'
                        }`}
                      >
                        <Heart className={`w-3.5 h-3.5 ${savedInFavorites ? 'fill-current' : ''}`} />
                        <span>
                          {savedInFavorites
                            ? (isEnglish ? 'Saved' : 'محفوظ')
                            : (isEnglish ? 'Save' : 'حفظ')}
                        </span>
                      </button>
                    </div>

                    {/* 2. طريقة المعالجة والتحميص */}
                    {displayProcessing && (
                      <div className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-[#E9F2E4] dark:bg-emerald-950/60 text-[#31691D] dark:text-[#7BC662] text-xs font-semibold">
                        <Coffee className="w-3.5 h-3.5 shrink-0" />
                        <span>{displayProcessing}</span>
                      </div>
                    )}
                  </div>

                  {/* الوصف المختصر للمحصول */}
                  {displayDesc && (
                    <p className="font-body-sm text-xs sm:text-[13px] text-on-surface-variant dark:text-gray-300 leading-relaxed line-clamp-3">
                      {displayDesc}
                    </p>
                  )}

                  {/* 3. خيارات الحجم والوزن مع السعر بالدولار والريال اليمني */}
                  <div className="space-y-3 pt-2.5 border-t border-surface-container dark:border-emerald-900/30">
                    {Array.isArray(activeProduct.variants) && activeProduct.variants.length > 0 && (
                      <div>
                        <span className="text-xs font-bold text-on-surface dark:text-gray-200 block mb-2">
                          {t('product.variantLabel')}
                        </span>
                        <div className="flex flex-wrap gap-2">
                          {activeProduct.variants.map((v) => {
                            const isSelected = selectedVariant?.id === v.id;
                            const vLabel = isEnglish ? (v.label_en || v.label) : v.label;
                            return (
                              <button
                                key={v.id}
                                type="button"
                                onClick={() => setSelectedVariant(v)}
                                className={`px-3 py-1.5 rounded-xl text-xs font-semibold border transition-all cursor-pointer flex items-center gap-1.5 ${
                                  isSelected
                                    ? 'bg-primary dark:bg-emerald-700 text-on-primary border-primary dark:border-emerald-600 shadow-xs'
                                    : 'bg-surface-container-low dark:bg-emerald-950/30 text-on-surface dark:text-gray-300 border-surface-container dark:border-emerald-900/50 hover:border-primary/40'
                                }`}
                              >
                                <span>{vLabel}</span>
                                <span className="opacity-85">(${Number(v.price).toFixed(2)})</span>
                              </button>
                            );
                          })}
                        </div>
                      </div>
                    )}

                    {/* عرض السعر بالعملة الأصلية وما يعادله باستخدام سعر الصرف المعتمد من الخادم */}
                    <div className="flex items-baseline gap-2.5 flex-wrap">
                      <span className="font-headline-lg text-2xl sm:text-[26px] text-primary dark:text-[#7BC662] font-extrabold tracking-tight" dir="ltr">
                        {primaryTotalLabel}
                      </span>
                      {secondaryTotalLabel && (
                        <span className="font-body-md text-xs sm:text-sm text-secondary dark:text-gray-400 font-semibold">
                          {secondaryTotalLabel}
                        </span>
                      )}
                    </div>
                  </div>

                  {/* 4. حقل الملاحظات الاختيارية */}
                  <div className="text-start">
                    <div className="flex items-center justify-between mb-1.5">
                      <label
                        htmlFor="product-modal-notes"
                        className="text-xs font-bold text-on-surface dark:text-gray-200 flex items-center gap-1.5"
                      >
                        <FileText className="w-3.5 h-3.5 text-primary dark:text-emerald-400" />
                        <span>
                          {isEnglish
                            ? 'Optional Notes (Grind / Delivery)'
                            : 'ملاحظات إضافية (اختياري)'}
                        </span>
                      </label>
                      <span className="text-[10px] text-on-surface-variant dark:text-gray-400 font-mono">
                        {notes.length}/1000
                      </span>
                    </div>
                    <textarea
                      id="product-modal-notes"
                      rows={2}
                      maxLength={1000}
                      value={notes}
                      onChange={(e) => setNotes(e.target.value.slice(0, 1000))}
                      placeholder={
                        isEnglish
                          ? 'Any specific requirements or delivery notes...'
                          : 'أي متطلبات خاصة أو تعليمات للتوصيل...'
                      }
                      className="w-full text-xs p-2.5 rounded-xl border border-surface-container dark:border-emerald-900/50 bg-surface-container-low/50 dark:bg-emerald-950/20 text-on-surface dark:text-gray-200 placeholder-on-surface-variant/50 focus:outline-none focus:border-primary dark:focus:border-emerald-500 focus:ring-1 focus:ring-primary transition-all resize-none font-body-sm"
                    />
                  </div>

                  {/* محدد الكمية المطلوبة */}
                  <div className="flex items-center justify-between gap-3 pt-2 border-t border-surface-container dark:border-emerald-900/30">
                    <span className="text-xs font-bold text-on-surface dark:text-white">
                      {t('product.requiredQuantity')}
                    </span>
                    <div className="flex items-center bg-surface-container-low dark:bg-emerald-950/40 rounded-xl border border-outline-variant/60 dark:border-emerald-800/50 p-1">
                      <button
                        type="button"
                        onClick={handleDecrease}
                        aria-label={t('product.decreaseQty')}
                        className="w-8 h-8 rounded-lg flex items-center justify-center bg-white dark:bg-emerald-900/70 hover:bg-surface-container dark:hover:bg-emerald-800 text-on-surface dark:text-white shadow-xs active:scale-90 font-bold transition-all cursor-pointer"
                      >
                        -
                      </button>
                      <span className="font-label-md text-label-md font-bold px-3.5 text-on-surface dark:text-white text-center min-w-[36px]">
                        {quantity}
                      </span>
                      <button
                        type="button"
                        onClick={handleIncrease}
                        aria-label={t('product.increaseQty')}
                        className="w-8 h-8 rounded-lg flex items-center justify-center bg-white dark:bg-emerald-900/70 hover:bg-surface-container dark:hover:bg-emerald-800 text-on-surface dark:text-white shadow-xs active:scale-90 font-bold transition-all cursor-pointer"
                      >
                        +
                      </button>
                    </div>
                  </div>
                </div>

                {/* أزرار الإجراءات: أضف للطلب وطلب حجز للمحصول */}
                <div className="grid grid-cols-1 sm:grid-cols-12 gap-2.5 pt-1">
                  <button
                    type="button"
                    onClick={handleAddToCartClick}
                    className={`${
                      activeProduct.is_reservable ? 'sm:col-span-7' : 'sm:col-span-12'
                    } py-3 px-4 rounded-xl bg-primary hover:bg-[#204613] dark:bg-emerald-700 dark:hover:bg-emerald-600 text-on-primary hover:shadow-lg active:scale-[0.98] transition-all duration-200 font-label-lg text-label-lg font-bold shadow-md flex items-center justify-center gap-2 cursor-pointer`}
                  >
                    <ShoppingBag className="w-5 h-5" />
                    <span>{t('product.addToOrder')}</span>
                  </button>

                  {activeProduct.is_reservable && (
                    <button
                      type="button"
                      onClick={handleReserveClick}
                      className="sm:col-span-5 py-3 px-3 rounded-xl border-2 border-primary dark:border-emerald-600 text-primary dark:text-emerald-300 hover:bg-primary/10 dark:hover:bg-emerald-950/50 active:scale-[0.98] transition-all duration-200 font-label-md text-label-md font-bold flex items-center justify-center gap-1.5 bg-surface-container-lowest dark:bg-[#0E1A14] cursor-pointer"
                    >
                      <Calendar className="w-4 h-4" />
                      <span>{t('product.reserve')}</span>
                    </button>
                  )}
                </div>
              </div>
            </div>
          </motion.div>
        </div>
      )}
    </AnimatePresence>,
    document.body
  );
}
