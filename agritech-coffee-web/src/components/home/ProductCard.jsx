import { useState, useRef, useEffect } from 'react';
import { motion, useMotionValue, useSpring, useTransform } from 'framer-motion';
import { ShoppingBag, Check, MapPin, Heart } from 'lucide-react';
import { useCart } from '../../context/CartContext';
import { useFavorites } from '../../context/FavoritesContext';
import { useSettings } from '../../context/SettingsContext';
import { openWhatsAppInquiry } from '../../services/whatsapp';
import WhatsAppIcon from '../icons/WhatsAppIcon';

// مكوّن بطاقة المحصول المستقل بتصميم متجاوب يدعم إضافة السلة المباشرة والاستفسار السريع عبر واتساب
export default function ProductCard({
  product,
  onClick = () => {},
  index = 0,
}) {
  const { addToCart, triggerFlyToCart } = useCart();
  const { isFavorite, toggleFavorite } = useFavorites();
  const { t, settings, isEnglish, convertUsdToYer, convertYerToUsd, exchangeRateStatus } = useSettings();
  const savedInFavorites = isFavorite(product);

  // مرجع البطاقة وحالة أجهزة سطح المكتب
  const cardRef = useRef(null);
  const [isDesktopMouse, setIsDesktopMouse] = useState(() => {
    if (typeof window !== 'undefined' && window.matchMedia) {
      return window.matchMedia('(pointer: fine)').matches;
    }
    return false;
  });

  // متابعة التغيير في نوع المؤشر أو الشاشة
  useEffect(() => {
    if (typeof window === 'undefined' || !window.matchMedia) return;
    const media = window.matchMedia('(pointer: fine)');
    const listener = (e) => setIsDesktopMouse(e.matches);
    media.addEventListener('change', listener);
    return () => media.removeEventListener('change', listener);
  }, []);

  // قيم الحركة لميلان البطاقة مع الماوس
  const x = useMotionValue(0);
  const y = useMotionValue(0);

  // نوابض تخميد ناعمة للميلان الفيزيائي
  const mouseXSpring = useSpring(x, { stiffness: 240, damping: 20 });
  const mouseYSpring = useSpring(y, { stiffness: 240, damping: 20 });

  // تحويل إحداثيات المؤشر إلى زوايا ميلان لا تتجاوز ±6 درجات
  const rotateX = useTransform(mouseYSpring, [-0.5, 0.5], ['6deg', '-6deg']);
  const rotateY = useTransform(mouseXSpring, [-0.5, 0.5], ['-6deg', '6deg']);

  // موضع لمعة الإضاءة المتتبعة للمؤشر فوق البطاقة
  const [sheenPosition, setSheenPosition] = useState({ x: 50, y: 50, opacity: 0 });

  // حالة التنبيه المرئي الخفيف عند إضافة المنتج للسلة بنجاح
  const [isAdded, setIsAdded] = useState(false);

  // تفعيل تأثير الميلان فقط عند تمكين الإعداد واستخدام شاشة سطح مكتب
  const isTiltActive = Boolean(settings?.enableCard3DTilt && isDesktopMouse);

  // تحديث الميلان واللمعة عند تحرك المؤشر فوق البطاقة
  const handleMouseMove = (e) => {
    if (!isTiltActive || !cardRef.current) return;
    const rect = cardRef.current.getBoundingClientRect();
    const mouseX = e.clientX - rect.left;
    const mouseY = e.clientY - rect.top;

    x.set(mouseX / rect.width - 0.5);
    y.set(mouseY / rect.height - 0.5);

    setSheenPosition({
      x: (mouseX / rect.width) * 100,
      y: (mouseY / rect.height) * 100,
      opacity: 1,
    });
  };

  // استعادة الوضع الطبيعي عند مغادرة المؤشر للبطاقة
  const handleMouseLeave = () => {
    x.set(0);
    y.set(0);
    setSheenPosition((prev) => ({ ...prev, opacity: 0 }));
  };

  // اختيار الحقول المناسبة بحسب اللغة الحالية مع بدائل احتياطية موثوقة
  const displayName = isEnglish ? (product.name_en || product.name) : product.name;
  const displayBadge = isEnglish ? (product.badge_en || product.badge) : product.badge;
  const displayOrigin = isEnglish ? (product.origin_en || product.origin) : product.origin;
  const displayDesc = isEnglish ? (product.description_en || product.description) : product.description;

  // استخراج السطر الفرعي العام سواء كان للبن أو لأي محصول زراعي آخر
  const displaySubtitle = isEnglish
    ? (product.subtitle_en || product.subtitle || `${product.weight_en || product.weight || ''} - ${product.roast_level_en || product.roast_level || ''}`)
    : (product.subtitle || `${product.weight || ''} - ${product.roast_level || ''}`);

  // احتساب الأسعار المزدوجة (USD و YER) من بيانات الخادم أو سعر الصرف الحي فقط (بدون أي رقم 250 ثابت)
  const productCurrency = product.currency === 'YER' ? 'YER' : 'USD';
  const primaryPriceLabel = productCurrency === 'YER'
    ? `${Math.round(Number(product.price || 0)).toLocaleString()} ${t('product.yerUnit')}`
    : `$${Number(product.price || 0).toFixed(2)}`;

  const convertedSecondaryLabel = (() => {
    if (productCurrency === 'USD') {
      const yer = product.price_yer !== null && product.price_yer !== undefined
        ? Math.round(Number(product.price_yer))
        : convertUsdToYer(product.price);
      if (yer !== null) return `(${yer.toLocaleString()} ${t('product.yerUnit')})`;
      return exchangeRateStatus === 'loading' ? (isEnglish ? '(Loading rate...)' : '(جاري جلب الصرف...)') : null;
    }
    const usd = product.price_usd !== null && product.price_usd !== undefined
      ? Number(product.price_usd)
      : convertYerToUsd(product.price);
    if (usd !== null) return `($${usd.toFixed(2)})`;
    return exchangeRateStatus === 'loading' ? (isEnglish ? '(Loading rate...)' : '(جاري جلب الصرف...)') : null;
  })();

  // معالجة النقر على زر الإضافة للسلة مع تأثير الطيران دون فتح واتساب
  const handleAddClick = (e) => {
    e.stopPropagation();

    // إطلاق تأثير طيران صورة المحصول للسلة إذا كان مفعلاً
    if (settings?.enableFlyToCart && triggerFlyToCart) {
      const cardContainer = cardRef.current || e.currentTarget.closest('.group');
      const cardImage = cardContainer?.querySelector('img');
      const startRect = cardImage ? cardImage.getBoundingClientRect() : e.currentTarget.getBoundingClientRect();
      const targetElement = document.getElementById('navbar-cart-icon');
      const targetRect = targetElement ? targetElement.getBoundingClientRect() : null;

      if (startRect && targetRect) {
        triggerFlyToCart({
          id: `${product.id}-${Date.now()}`,
          imageUrl: product.image_url,
          startRect,
          targetRect,
        });
      }
    }

    addToCart(product, 1, { openDrawer: false });
    setIsAdded(true);
    setTimeout(() => {
      setIsAdded(false);
    }, 1500);
  };

  // معالجة النقر على زر الاستفسار لفتح رسالة استفسار مخصصة عبر واتساب
  const handleInquiryClick = (e) => {
    e.stopPropagation();
    openWhatsAppInquiry(product, isEnglish);
  };

  return (
    <motion.div
      ref={cardRef}
      data-index={index}
      onClick={onClick}
      onMouseMove={handleMouseMove}
      onMouseLeave={handleMouseLeave}
      style={
        isTiltActive
          ? {
              rotateX,
              rotateY,
              transformStyle: 'preserve-3d',
            }
          : undefined
      }
      className="relative group cursor-pointer flex flex-col justify-between bg-[#F9FBF7] dark:bg-[#191F1A] rounded-2xl overflow-hidden shadow-sm hover:shadow-md hover:-translate-y-1 transition-all duration-300 ease-out border border-primary/15 dark:border-[#7BC662]/15 hover:border-primary/35 dark:hover:border-[#7BC662]/35 text-start"
    >
      {/* لمعة ضوئية ناعمة تتبع المؤشر في وضع 3D Tilt */}
      {isTiltActive && (
        <div
          className="pointer-events-none absolute inset-0 z-20 rounded-2xl transition-opacity duration-300"
          style={{
            opacity: sheenPosition.opacity ? 0.35 : 0,
            background: `radial-gradient(circle 220px at ${sheenPosition.x}% ${sheenPosition.y}%, rgba(255, 255, 255, 0.4), transparent 80%)`,
          }}
        />
      )}

      <div>
        {/* حاوية صورة المنتج المدمجة والمرنة مع الشارة التعريفية العلوية */}
        <div className="relative w-full h-44 sm:h-48 bg-surface-container-low/70 overflow-hidden">
          <img
            src={product.image_url}
            alt={displayName}
            className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-500 ease-out"
          />
          {displayBadge && (
            <div className="absolute top-2.5 rtl:right-2.5 ltr:left-2.5 bg-primary text-on-primary px-2.5 py-0.5 rounded-lg text-xs shadow-sm font-semibold">
              {displayBadge}
            </div>
          )}

          {/* زر المفضلة السريع في زاوية الصورة دون فتح نافذة التفاصيل */}
          <button
            type="button"
            onClick={(e) => {
              e.stopPropagation();
              toggleFavorite(product);
            }}
            aria-label={
              savedInFavorites
                ? (isEnglish ? 'Remove from favorites' : 'إزالة من المفضلة')
                : (isEnglish ? 'Add to favorites' : 'حفظ في المفضلة')
            }
            aria-pressed={savedInFavorites}
            title={
              savedInFavorites
                ? (isEnglish ? 'Remove from favorites' : 'إزالة من المفضلة')
                : (isEnglish ? 'Save to favorites' : 'حفظ في المفضلة')
            }
            className={`absolute top-2.5 rtl:left-2.5 ltr:right-2.5 w-9 h-9 rounded-full flex items-center justify-center backdrop-blur-md border transition-all duration-200 cursor-pointer shadow-sm ${
              savedInFavorites
                ? 'bg-[#F9FBF7]/95 border-[#C23B2B]/25 text-[#C23B2B] scale-105 dark:bg-[#232b24]/95 dark:border-[#C23B2B]/40'
                : 'bg-[#F9FBF7]/85 border-primary/15 text-[#3F4A3C] hover:text-[#31691D] hover:bg-[#F9FBF7] dark:bg-[#1a221b]/85 dark:border-[#7BC662]/20 dark:text-[#d5dbd3]'
            }`}
          >
            <Heart className={`w-4 h-4 transition-transform ${savedInFavorites ? 'fill-current scale-105' : ''}`} />
          </button>
          {/* شارة المنطقة الزراعية بخلفية ضبابية في الزاوية السفلية للصورة */}
          {displayOrigin && (
            <div className="absolute bottom-2.5 rtl:right-2.5 ltr:left-2.5 inline-flex items-center gap-1 px-2.5 py-1 rounded-lg backdrop-blur-md bg-[#142610]/70 text-[#F9FBF7] text-[11px] font-semibold shadow-sm border border-[#F9FBF7]/15">
              <MapPin className="w-3 h-3 text-[#7BC662] shrink-0" />
              <span className="truncate max-w-[160px]">{displayOrigin}</span>
            </div>
          )}
        </div>

        {/* تفاصيل المحصول المنسقة والمحكمة: الاسم والسطر الفرعي والسعر والوصف */}
        <div className="p-3.5 sm:p-4 space-y-2">
          <h3 className="text-base font-bold text-[#1A2B15] dark:text-white line-clamp-1 group-hover:text-[#31691D] transition-colors duration-200">
            {displayName}
          </h3>

          {/* السطر الفرعي العام المتكيف مع أي محصول */}
          <p className="text-xs text-[#556650] dark:text-gray-400 font-medium line-clamp-1">
            {displaySubtitle}
          </p>

          {/* عرض السعر الأساسي بالعملة الأصلية (USD أو YER) مع المقابل المعتمد من سعر الصرف */}
          <div className="flex items-baseline gap-1.5 pt-0.5 flex-wrap">
            <span className="text-lg sm:text-xl text-primary dark:text-[#7BC662] font-extrabold tracking-tight" dir="ltr">
              {primaryPriceLabel}
            </span>
            {convertedSecondaryLabel && (
              <span className="text-xs text-[#556650] dark:text-gray-400 font-normal">
                {convertedSecondaryLabel}
              </span>
            )}
          </div>

          <p className="text-xs text-[#556650] dark:text-gray-300 line-clamp-2 leading-relaxed">
            {displayDesc}
          </p>
        </div>
      </div>

      {/* زرا الإجراءات بهوية المنصة الأصلية: أضف للسلة كزر أساسي واستفسار كزر ثانوي */}
      <div className="p-3.5 sm:p-4 pt-0 grid grid-cols-2 gap-2">
        {/* الزر الأساسي البارز بلون الهوية الأخضر الزيتوني */}
        <button
          type="button"
          onClick={handleAddClick}
          className="flex items-center justify-center gap-1.5 py-2.5 px-2.5 rounded-xl bg-primary hover:bg-primary-hover text-on-primary shadow-xs hover:shadow-sm active:scale-95 transition-all text-center text-xs font-bold cursor-pointer"
        >
          {isAdded ? (
            <>
              <Check className="w-3.5 h-3.5 text-on-primary shrink-0" />
              <span>{t('product.added')}</span>
            </>
          ) : (
            <>
              <ShoppingBag className="w-3.5 h-3.5 text-on-primary shrink-0" />
              <span>{t('product.addToCart')}</span>
            </>
          )}
        </button>

        {/* الزر الثانوي بإطار رفيع وخلفية شفافة بنفس لون الهوية */}
        <button
          type="button"
          onClick={handleInquiryClick}
          className="flex items-center justify-center gap-1.5 py-2.5 px-2.5 rounded-xl border border-primary/35 bg-transparent hover:bg-primary-container/70 text-primary dark:border-[#7BC662]/35 dark:bg-transparent dark:hover:bg-[#7BC662]/10 dark:text-[#7BC662] active:scale-95 transition-all text-center text-xs font-semibold cursor-pointer"
        >
          <WhatsAppIcon className="w-3.5 h-3.5 shrink-0" />
          <span>{t('product.inquire')}</span>
        </button>
      </div>
    </motion.div>
  );
}
