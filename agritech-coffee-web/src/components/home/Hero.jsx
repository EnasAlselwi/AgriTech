import { useState, useRef } from 'react';
import { motion, useMotionValue, useSpring, useTransform } from 'framer-motion';
import {
  BadgeCheck,
  ArrowDown,
  Mountain,
  Search,
  ShoppingBag,
} from 'lucide-react';
import HeroAmbientBackground from './HeroAmbientBackground';
import HeroParticlesBackground from './HeroParticlesBackground';
import { useSettings } from '../../context/SettingsContext';
import { USE_MOCK_API } from '../../services/api';
import { mockProducts } from '../../data/mockData';

// مكوّن الواجهة الترحيبية المبسّطة بهوية زيتونية وكريمية مع مجسّم هاتف يعرض أحدث المحاصيل الحية
// المدخلات: products، isLoading، error، onSelectProduct، onBrowseStore | المخرجات: قسم الواجهة الرئيسية
export default function Hero({
  products = [],
  isLoading = false,
  error = null,
  onSelectProduct = () => {},
  onBrowseStore,
}) {
  const { t, settings, isEnglish } = useSettings();
  const heroBg = settings?.heroBackground || 'ambient';

  // تتبع إحداثيات مؤشر الماوس لميلان مجسم الهاتف ثلاثي الأبعاد
  const heroContainerRef = useRef(null);
  const mouseX = useMotionValue(0);
  const mouseY = useMotionValue(0);

  // نوابض فيزيائية ناعمة وسريعة الاستجابة لزوايا الميلان
  const springConfig = { stiffness: 180, damping: 24 };
  const smoothMouseX = useSpring(mouseX, springConfig);
  const smoothMouseY = useSpring(mouseY, springConfig);

  // زوايا دوران مجسم الهاتف ثلاثي الأبعاد
  const phoneRotateX = useTransform(smoothMouseY, [-0.5, 0.5], ['10deg', '-10deg']);
  const phoneRotateY = useTransform(smoothMouseX, [-0.5, 0.5], ['-16deg', '8deg']);

  // لمعة الإضاءة الزجاجية فوق شاشة الهاتف
  const [phoneGlare, setPhoneGlare] = useState({ x: 50, y: 50, opacity: 0 });

  // تفاعل الزر المغناطيسي
  const [magneticOffset, setMagneticOffset] = useState({ x: 0, y: 0 });

  const handleMagneticMove = (e) => {
    const { clientX, clientY, currentTarget } = e;
    const { left, top, width, height } = currentTarget.getBoundingClientRect();
    const centerX = left + width / 2;
    const centerY = top + height / 2;
    setMagneticOffset({
      x: (clientX - centerX) * 0.25,
      y: (clientY - centerY) * 0.25,
    });
  };

  const handleMagneticLeave = () => {
    setMagneticOffset({ x: 0, y: 0 });
  };

  // معالجة حركة الماوس العامة في القسم الترحيبي
  const handleHeroMouseMove = (e) => {
    if (!heroContainerRef.current) return;
    const rect = heroContainerRef.current.getBoundingClientRect();
    const xPct = (e.clientX - rect.left) / rect.width - 0.5;
    const yPct = (e.clientY - rect.top) / rect.height - 0.5;

    mouseX.set(xPct);
    mouseY.set(yPct);

    setPhoneGlare({
      x: ((e.clientX - rect.left) / rect.width) * 100,
      y: ((e.clientY - rect.top) / rect.height) * 100,
      opacity: 0.35,
    });
  };

  const handleHeroMouseLeave = () => {
    mouseX.set(0);
    mouseY.set(0);
    setPhoneGlare((prev) => ({ ...prev, opacity: 0 }));
  };

  // دالة الانتقال إلى صفحة المتجر أو التمرير السلس إلى شبكة المحاصيل
  const handleScrollToProducts = () => {
    if (typeof onBrowseStore === 'function') {
      onBrowseStore();
      return;
    }
    const productsSection = document.getElementById('coffee-products');
    if (productsSection) {
      productsSection.scrollIntoView({ behavior: 'smooth' });
    }
  };

  // في الوضع الحي (!USE_MOCK_API) نعرض أحدث 4 منتجات معتمدة مرتبة من الأحدث أولاً لضمان ظهور أي محصول جديد في المقدمة
  const sourceProducts = USE_MOCK_API
    ? (Array.isArray(products) && products.length > 0 ? products : mockProducts)
    : (Array.isArray(products) ? products : []);
  const miniCrops = [...sourceProducts]
    .sort((a, b) => {
      const dateA = a?.published_at ? Date.parse(a.published_at) : 0;
      const dateB = b?.published_at ? Date.parse(b.published_at) : 0;
      if (Number.isFinite(dateB) && Number.isFinite(dateA) && dateB !== dateA) {
        return dateB - dateA;
      }
      return Number(b?.product_id ?? b?.id ?? 0) - Number(a?.product_id ?? a?.id ?? 0);
    })
    .slice(0, 4);

  return (
    <section
      ref={heroContainerRef}
      onMouseMove={handleHeroMouseMove}
      onMouseLeave={handleHeroMouseLeave}
      className="relative w-full overflow-hidden bg-transparent py-20 sm:py-24 lg:py-24 min-h-[calc(100vh-5rem)] flex flex-col justify-center transition-colors duration-300"
    >
      {/* خلفية الواجهة الترحيبية التفاعلية حسب الإعداد المختار */}
      {heroBg === 'particles' && <HeroParticlesBackground />}
      {heroBg === 'ambient' && <HeroAmbientBackground />}

      {/* نقشة هندسية خافتة جداً في الخلفية لسطح المكتب فقط دون كرات زخرفية مزدحمة */}
      <div
        className="absolute inset-0 pointer-events-none opacity-0 md:opacity-[0.025] dark:md:opacity-[0.04] hidden md:block"
        style={{
          backgroundImage: 'radial-gradient(circle, currentColor 1px, transparent 1px)',
          backgroundSize: '24px 24px',
        }}
      />

      <div className="w-full max-w-7xl mx-auto px-4 sm:px-margin relative z-10">
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 lg:gap-12 items-center w-full">
          
          {/* ============================================================== */}
          {/* الجهة اليمنى: عمود نصي مركّز وواضح بعناصر أساسية فقط */}
          {/* ============================================================== */}
          <div className="lg:col-span-7 min-w-0 w-full flex flex-col items-start text-start space-y-4 sm:space-y-4">
            
            {/* الشارة العلوية المختصرة */}
            <div className="hidden md:inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-[#E9F2E4] dark:bg-[#142610] backdrop-blur-md border border-[#31691D]/20 dark:border-[#7BC662]/30 text-[#31691D] dark:text-[#7BC662] shadow-xs text-xs font-semibold">
              <BadgeCheck className="w-4 h-4 text-[#31691D] dark:text-[#7BC662]" />
              <span>{t('hero.badge')}</span>
            </div>

            {/* العنوان الرئيسي */}
            <h1 className="w-full max-w-full break-words font-headline-lg text-[22px] sm:text-3xl lg:text-[40px] xl:text-[44px] lg:leading-[50px] xl:leading-[54px] font-black text-[#1A2B15] dark:text-white tracking-tight leading-snug">
              {t('hero.title')}
            </h1>

            {/* الوصف الموجز بحد أقصى سطران للحفاظ على التوازن البصري */}
            <p className="font-body-lg text-sm sm:text-base text-on-surface-variant dark:text-[#E9F2E4]/85 leading-relaxed max-w-xl line-clamp-2">
              {t('hero.description')}
            </p>

            {/* زر الإجراء الرئيسي بنص أساسي واحد واضح */}
            <div className="w-full sm:w-auto pt-1">
              <motion.button
                type="button"
                onClick={handleScrollToProducts}
                onMouseMove={handleMagneticMove}
                onMouseLeave={handleMagneticLeave}
                animate={{ x: magneticOffset.x, y: magneticOffset.y }}
                transition={{ type: 'spring', stiffness: 220, damping: 14, mass: 0.15 }}
                whileHover={{ scale: 1.02 }}
                whileTap={{ scale: 0.97 }}
                className="w-full sm:w-auto inline-flex items-center justify-between gap-4 px-5 py-3 rounded-2xl bg-white dark:bg-[#122019] text-[#1A2B15] dark:text-white hover:bg-[#F4F7F2] dark:hover:bg-[#16271f] active:scale-95 transition-all shadow-lg shadow-[#142610]/10 border border-[#DCE5D8] dark:border-[#31691D]/40 cursor-pointer group"
              >
                <span className="font-bold text-sm sm:text-base text-[#1A2B15] dark:text-white leading-tight">
                  {t('hero.browseStore')}
                </span>
                <div className="w-8 h-8 rounded-xl bg-[#31691D] group-hover:bg-[#255215] text-white flex items-center justify-center shrink-0 group-hover:translate-y-0.5 transition-colors shadow-sm">
                  <ArrowDown className="w-4 h-4" />
                </div>
              </motion.button>
            </div>

          </div>

          {/* ============================================================== */}
          {/* الجهة اليسرى: مجسم هاتف متناسق الارتفاع + شارة واحدة هادئة */}
          {/* ============================================================== */}
          <div className="lg:col-span-5 min-w-0 w-full flex items-center justify-center relative pt-6 lg:pt-0">
            
            {/* حاوية المجسم ثلاثي الأبعاد مع شارة علوية هادئة فقط */}
            <div style={{ perspective: 1200 }} className="relative flex items-center justify-center max-w-full">

              {/* شارة واحدة هادئة في الزاوية العلوية (+42 مزرعة موثقة) */}
              <motion.div
                animate={{ y: [0, -6, 0] }}
                transition={{ duration: 4.5, repeat: Infinity, ease: 'easeInOut' }}
                className="absolute -top-3 rtl:left-0 sm:rtl:-left-4 ltr:right-0 sm:ltr:-right-4 z-20 pointer-events-none"
              >
                <div className="px-3 py-2 rounded-2xl bg-white/85 dark:bg-[#122019]/90 backdrop-blur-md border border-[#DCE5D8] dark:border-[#7BC662]/30 text-on-surface dark:text-white shadow-lg flex items-center gap-2 text-start">
                  <div className="w-7 h-7 rounded-lg bg-[#31691D] text-white flex items-center justify-center shrink-0">
                    <Mountain className="w-4 h-4" />
                  </div>
                  <div>
                    <span className="block font-black text-xs sm:text-sm text-[#31691D] dark:text-[#7BC662] leading-none">
                      +42
                    </span>
                    <span className="block text-[10px] text-on-surface-variant dark:text-gray-300 font-medium mt-0.5 whitespace-nowrap">
                      {t('hero.statsFarmsLabel')}
                    </span>
                  </div>
                </div>
              </motion.div>

              {/* مجسم الهاتف ثلاثي الأبعاد بتناسب طولي أنيق وتوزيع هادئ للمسافات الداخلية */}
              <motion.div
                style={{
                  rotateX: phoneRotateX,
                  rotateY: phoneRotateY,
                  transformStyle: 'preserve-3d',
                }}
                className="w-[255px] sm:w-[292px] min-h-[430px] rounded-[40px] border-[7px] border-[#142610] dark:border-[#31691D]/80 bg-[#142610] p-2.5 shadow-2xl shadow-[#142610]/70 flex flex-col relative overflow-hidden select-none"
              >
                {/* شريط الكاميرا والحساسات العلوي (Dynamic Island) */}
                <div className="w-24 h-4 rounded-full bg-black mx-auto mb-2.5 flex items-center justify-center gap-1.5 shadow-inner z-20 relative shrink-0">
                  <span className="w-2 h-2 rounded-full bg-[#142610]" />
                  <span className="w-1.5 h-1.5 rounded-full bg-[#7BC662]" />
                </div>

                {/* شاشة الهاتف الحقيقية المصغّرة بتوزيع هادئ يمنع الفراغ الداكن */}
                <div className="bg-[#142610] text-white rounded-[30px] p-3.5 pb-4 flex-1 flex flex-col gap-3 overflow-hidden">
                  
                  {/* ترويسة التطبيق المصغرة */}
                  <div className="flex items-center justify-between pb-2.5 border-b border-white/10">
                    <span className="text-[11px] font-bold text-[#7BC662] truncate">
                      {t('hero.phoneAppTitle')}
                    </span>
                    <div className="w-5 h-5 rounded-md bg-[#31691D] text-[#7BC662] flex items-center justify-center">
                      <ShoppingBag className="w-3 h-3 text-[#7BC662]" />
                    </div>
                  </div>

                  {/* شريط بحث مصغّر داخل التطبيق */}
                  <div className="rounded-xl bg-white/10 px-2.5 py-2 text-[9px] text-white/60 flex items-center gap-1.5">
                    <Search className="w-3 h-3 text-[#7BC662] shrink-0" />
                    <span className="truncate">{t('hero.phoneSearchPlaceholder')}</span>
                  </div>

                  {/* عنوان قائمة المحاصيل داخل الشاشة مع مؤشر حالة الاتصال */}
                  <div className="flex items-center justify-between text-[10px] text-white/80 font-bold">
                    <span>{t('hero.phoneFeaturedTag')}</span>
                    <span className="text-[#7BC662] text-[9px] font-semibold">
                      • {isEnglish ? 'Connected' : 'متصل'}
                    </span>
                  </div>

                  {/* شبكة مصغّرة من أحدث المحاصيل المعتمدة مع ارتفاع متوازن للصورة حسب العدد */}
                  {isLoading && miniCrops.length === 0 ? (
                    <div className="grid grid-cols-2 gap-2.5 items-start content-start">
                      {[0, 1].map((slot) => (
                        <div
                          key={slot}
                          className="rounded-xl bg-white/5 border border-white/10 p-2 animate-pulse flex flex-col gap-2"
                        >
                          <div className="w-full h-32 sm:h-36 rounded-lg bg-white/10" />
                          <div className="h-2 bg-white/15 rounded w-3/4" />
                          <div className="h-2 bg-[#7BC662]/30 rounded w-1/2" />
                        </div>
                      ))}
                    </div>
                  ) : miniCrops.length === 0 ? (
                    <div className="flex-1 min-h-[160px] flex flex-col items-center justify-center text-center px-2 py-4 rounded-xl bg-white/5 border border-white/10">
                      <ShoppingBag className="w-5 h-5 text-[#7BC662] mb-1.5 opacity-80" />
                      <span className="text-[10px] font-bold text-white/90">
                        {error
                          ? (isEnglish ? 'Unable to load products' : 'تعذر تحميل المحاصيل')
                          : (isEnglish ? 'No approved lots yet' : 'لا توجد محاصيل معتمدة حالياً')}
                      </span>
                    </div>
                  ) : (
                    <div className="grid grid-cols-2 gap-2.5 items-start content-start">
                      {miniCrops.map((item) => {
                        const itemName = isEnglish ? (item.name_en || item.name) : item.name;
                        const priceText = item.currency === 'YER'
                          ? `${Math.round(Number(item.price || 0)).toLocaleString()} ${t('product.yerUnit')}`
                          : `$${Number(item.price || 0).toFixed(2)}`;
                        const imageHeightClass = miniCrops.length <= 2
                          ? 'h-32 sm:h-36'
                          : 'h-20 sm:h-24';

                        return (
                          <div
                            key={item.id}
                            onClick={() => onSelectProduct(item)}
                            className="rounded-xl bg-white/5 hover:bg-white/10 border border-white/10 p-2 flex flex-col gap-2 cursor-pointer transition-all hover:scale-[1.02] active:scale-95 group text-start"
                          >
                            {/* ارتفاع متوازن لصورة البطاقة يمنع الفراغ الداكن أسفلها */}
                            <div className={`w-full ${imageHeightClass} rounded-lg overflow-hidden bg-black/40 shrink-0`}>
                              <img
                                src={item.image_url}
                                alt={itemName}
                                className="w-full h-full object-cover group-hover:scale-105 transition-transform"
                              />
                            </div>
                            <div className="min-w-0">
                              <span className="block text-[9.5px] font-bold text-white truncate leading-tight">
                                {itemName}
                              </span>
                              <span className="block text-[9.5px] font-extrabold text-[#7BC662] mt-1" dir="ltr">
                                {priceText}
                              </span>
                            </div>
                          </div>
                        );
                      })}
                    </div>
                  )}

                  {/* شريط سفلي هادئ يوازن المساحة السفلية لشاشة الهاتف */}
                  <div className="mt-auto pt-2.5 border-t border-white/10 flex items-center justify-between text-[9px] text-white/60">
                    <span>{isEnglish ? 'Direct from Yemeni farms' : 'مباشرة من المزارع اليمنية'}</span>
                    <span className="text-[#7BC662] font-semibold">AgriMarket</span>
                  </div>

                </div>

                {/* لمعة إضاءة زجاجية تتحرك فوق شاشة الهاتف مع حركة المؤشر */}
                <div
                  className="pointer-events-none absolute inset-0 rounded-[40px] transition-opacity duration-300"
                  style={{
                    opacity: phoneGlare.opacity,
                    background: `radial-gradient(circle 240px at ${phoneGlare.x}% ${phoneGlare.y}%, rgba(255, 255, 255, 0.4), transparent 75%)`,
                  }}
                />
              </motion.div>

            </div>

          </div>

        </div>
      </div>
    </section>
  );
}
