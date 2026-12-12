import { Link } from 'react-router-dom';
import { motion } from 'framer-motion';
import {
  Mountain,
  MapPin,
  Sprout,
  Award,
  ShieldCheck,
  ArrowLeft,
  ArrowRight,
  Compass,
} from 'lucide-react';
import PlatformFeaturesSection from '../components/home/PlatformFeaturesSection';
import { useSettings } from '../context/SettingsContext';

// بيانات مناطق البن اليمني الأصيلة ومعايير زراعتها
const YEMENI_ORIGINS = [
  {
    id: 'haraz',
    categoryQuery: 'haraz',
    image: '/images/coffee-1.jpg',
    altitude: { ar: '2000 - 2400 متر', en: '2,000 - 2,400m' },
    name: { ar: 'مدرجات حراز', en: 'Haraz Terraces' },
    region: { ar: 'غرب صنعاء - اليمن', en: 'West Sana\'a, Yemen' },
    variety: { ar: 'العديني والدوائري الأصيل', en: 'Heirloom Udaini & Dawairi' },
    notes: {
      ar: 'إيحاءات التوت البري، الشوكولاتة الداكنة، والعسل الجبلي الطبيعي.',
      en: 'Wild berries, dark chocolate, and natural highland honey notes.',
    },
    desc: {
      ar: 'تُعد جبال حراز من أشهر مواطن البن المختص عالمياً، حيث تُزرع الأشجار على مدرجات حجرية تاريخية وتُجفف الحبوب طبيعياً تحت شمس المرتفعات.',
      en: 'Haraz mountains are world-renowned for specialty coffee grown on historic stone terraces and naturally sun-dried at high elevation.',
    },
  },
  {
    id: 'yafa',
    categoryQuery: 'roasted',
    image: '/images/coffee-3.jpg',
    altitude: { ar: '1800 - 2200 متر', en: '1,800 - 2,200m' },
    name: { ar: 'مرتفعات يافع', en: 'Yafa Highlands' },
    region: { ar: 'يافع - جنوب اليمن', en: 'Yafa, Southern Yemen' },
    variety: { ar: 'اليافعي الجبلي النادر', en: 'Rare Yafai Highland Variety' },
    notes: {
      ar: 'إيحاءات الكاكاو الغني، التوابل الدافئة، واللوز المحمص.',
      en: 'Rich cocoa, warm spices, and roasted almond undertones.',
    },
    desc: {
      ar: 'ينمو البن اليافعي في تربة جبلية خصبة بمناخ معتدل، ويشتهر بنكهته المتوازنة وعطريته الفريدة التي تحظى بإقبال كبير من محامص القهوة المختصة.',
      en: 'Yafa coffee thrives in mineral-rich mountain soil with a temperate climate, prized for balanced aroma and distinctive complexity.',
    },
  },
  {
    id: 'matari',
    categoryQuery: 'matari',
    image: '/images/coffee-2.jpg',
    altitude: { ar: '2100 - 2500 متر', en: '2,100 - 2,500m' },
    name: { ar: 'وديان بني مطر', en: 'Bani Matar Valleys' },
    region: { ar: 'بني مطر - صنعاء', en: 'Bani Matar, Sana\'a' },
    variety: { ar: 'المطري التاريخي الأصيل', en: 'Historic Matari Heirloom' },
    notes: {
      ar: 'قوام ممتلئ وحمضية فاكهية متوازنة مع نوتات التين المجفف والكراميل.',
      en: 'Full body and balanced fruity acidity with dried fig and caramel notes.',
    },
    desc: {
      ar: 'أحد أعرق أصناف البن اليمني المرتبطة باسم موكا التاريخي، يتميز بحصاد يدوي انتقائي للثمار الناضجة وتجفيف تقليدي يحافظ على نقاء الكوب.',
      en: 'Among the most historic Yemeni Mocha origins, selectively hand-picked at peak ripeness and traditionally sun-dried for cup clarity.',
    },
  },
];

// معايير الجودة والاعتماد للمحاصيل
const QUALITY_STANDARDS = [
  {
    id: 'handpicked',
    icon: Sprout,
    title: { ar: 'قطاف يدوي انتقائي', en: 'Selective Hand-Picking' },
    desc: {
      ar: 'يتم قطف ثمار الكرز الناضجة فقط بعناية يدوية لضمان تجانس النكهة وخلو المحصول من العيوب.',
      en: 'Only peak-ripe coffee cherries are harvested by hand to ensure uniform flavor and clean lots.',
    },
  },
  {
    id: 'cupping',
    icon: Award,
    title: { ar: 'فحص وتقييم الجودة', en: 'Cupping & Grading' },
    desc: {
      ar: 'تخضع كل دفعة لفحص الرطوبة والفرز اليدوي والتقييم الحسي قبل عرضها وتوريدها للمشترين.',
      en: 'Every harvest lot undergoes moisture checks, manual sorting, and sensory evaluation prior to listing.',
    },
  },
  {
    id: 'traceability',
    icon: ShieldCheck,
    title: { ar: 'توثيق المصدر المباشر', en: 'Direct Origin Traceability' },
    desc: {
      ar: 'نربط كل محصول بمنطقته الزراعية ومزارعه مباشرة لضمان الأصالة وتوفير تسعير عادل للمزارع.',
      en: 'Each lot is tied directly to its highland region and grower, guaranteeing authenticity and fair farm pricing.',
    },
  },
];

// صفحة المصادر والمزارعين: التعريف بمناطق البن اليمني ومعايير الجودة
export default function OriginsPage() {
  const { isEnglish } = useSettings();
  const lang = isEnglish ? 'en' : 'ar';
  const NavArrow = isEnglish ? ArrowRight : ArrowLeft;

  return (
    <div className="w-full py-space-lg bg-transparent">
      <div className="max-w-7xl mx-auto px-margin space-y-12">
        {/* 1. ترويسة الصفحة */}
        <div className="text-start max-w-3xl space-y-3">
          <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-[#E9F2E4] dark:bg-[#31691D]/20 text-[#31691D] dark:text-[#7BC662] border border-[#31691D]/20 dark:border-[#7BC662]/30 text-xs font-bold">
            <Compass className="w-3.5 h-3.5" />
            <span>{isEnglish ? 'Yemeni Coffee Origins & Quality' : 'المصادر والمزارعون ومعايير الجودة'}</span>
          </div>
          <h1 className="font-headline-lg text-2xl sm:text-3xl lg:text-4xl font-extrabold text-[#1A2B15] dark:text-white tracking-tight leading-snug">
            {isEnglish
              ? 'Authentic Yemeni Highland Coffee Regions'
              : 'موطن البن اليمني الأصيل من أعالي المدرجات الجبلية'}
          </h1>
          <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-300 leading-relaxed">
            {isEnglish
              ? 'Discover the heritage highland terroirs of Haraz, Yafa, and Bani Matar, and learn how we preserve crop authenticity and quality from farm to cup.'
              : 'تعرّف على أبرز مناطق زراعة البن المختص في اليمن (حراز، يافع، بني مطر)، ومعايير الجودة والتوثيق التي نعتمدها من المزرعة حتى التسليم.'}
          </p>
        </div>

        {/* 2. بطاقات مناطق البن اليمني الثلاث */}
        <section className="grid grid-cols-1 lg:grid-cols-3 gap-6">
          {YEMENI_ORIGINS.map((origin, idx) => (
            <motion.article
              key={origin.id}
              initial={{ opacity: 0, y: 18 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.4, delay: idx * 0.08 }}
              className="rounded-3xl bg-white dark:bg-[#122019] border border-[#DCE5D8] dark:border-emerald-900/40 overflow-hidden shadow-xs hover:shadow-lg transition-all flex flex-col justify-between text-start"
            >
              <div>
                {/* صورة المنطقة الزراعية مع شارة الارتفاع */}
                <div className="relative h-52 w-full overflow-hidden bg-surface-container">
                  <img
                    src={origin.image}
                    alt={origin.name[lang]}
                    className="w-full h-full object-cover"
                  />
                  <div className="absolute top-3 rtl:right-3 ltr:left-3 inline-flex items-center gap-1.5 px-3 py-1 rounded-xl bg-white/92 dark:bg-[#122019]/90 backdrop-blur-sm text-[#31691D] dark:text-[#7BC662] text-xs font-bold shadow-xs">
                    <Mountain className="w-3.5 h-3.5" />
                    <span>{origin.altitude[lang]}</span>
                  </div>
                </div>

                {/* تفاصيل المنطقة */}
                <div className="p-5 sm:p-6 space-y-3">
                  <div>
                    <span className="inline-flex items-center gap-1 text-xs font-semibold text-[#31691D] dark:text-[#7BC662]">
                      <MapPin className="w-3.5 h-3.5" />
                      <span>{origin.region[lang]}</span>
                    </span>
                    <h2 className="font-headline-sm text-xl font-bold text-[#1A2B15] dark:text-white mt-1">
                      {origin.name[lang]}
                    </h2>
                  </div>

                  <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-300 leading-relaxed">
                    {origin.desc[lang]}
                  </p>

                  <div className="space-y-2 pt-2 border-t border-[#DCE5D8]/70 dark:border-emerald-900/30 text-xs">
                    <div className="flex items-start justify-between gap-2">
                      <span className="text-[#556650] dark:text-gray-400 shrink-0">
                        {isEnglish ? 'Variety:' : 'السلالة:'}
                      </span>
                      <span className="font-bold text-[#1A2B15] dark:text-white text-end">
                        {origin.variety[lang]}
                      </span>
                    </div>
                    <div className="p-2.5 rounded-xl bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-gray-200 leading-relaxed">
                      <span className="font-bold text-[#31691D] dark:text-[#7BC662] block mb-0.5">
                        {isEnglish ? 'Flavor Profile' : 'الإيحاءات المميزة'}
                      </span>
                      {origin.notes[lang]}
                    </div>
                  </div>
                </div>
              </div>

              <div className="px-5 sm:px-6 pb-5 sm:pb-6">
                <Link
                  to={`/store?category=${origin.categoryQuery}`}
                  className="w-full py-2.5 px-4 rounded-xl bg-[#E9F2E4] hover:bg-[#31691D] text-[#31691D] hover:text-white dark:bg-[#162820] dark:text-[#7BC662] dark:hover:bg-[#31691D] dark:hover:text-white text-xs sm:text-sm font-bold flex items-center justify-center gap-2 transition-colors"
                >
                  <span>{isEnglish ? 'Explore Harvest Lots' : 'تصفح محاصيل المنطقة'}</span>
                  <NavArrow className="w-4 h-4" />
                </Link>
              </div>
            </motion.article>
          ))}
        </section>

        {/* 3. معايير الجودة والاعتماد */}
        <section className="space-y-6">
          <div className="text-start">
            <h2 className="font-headline-md text-xl sm:text-2xl font-extrabold text-[#1A2B15] dark:text-white">
              {isEnglish ? 'Our Quality & Verification Standards' : 'معايير الجودة والتوثيق الزراعي'}
            </h2>
            <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-300 mt-1">
              {isEnglish
                ? 'Three core pillars ensuring every coffee batch meets specialty excellence.'
                : 'ثلاث ركائز أساسية نلتزم بها لضمان وصول محصول بن مختص ونقي في كل طلب.'}
            </p>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-5">
            {QUALITY_STANDARDS.map((item) => {
              const Icon = item.icon;
              return (
                <div
                  key={item.id}
                  className="p-5 sm:p-6 rounded-2xl bg-white dark:bg-[#122019] border border-[#DCE5D8] dark:border-emerald-900/40 shadow-xs text-start space-y-3"
                >
                  <div className="w-11 h-11 rounded-xl bg-[#E9F2E4] dark:bg-[#162820] text-[#31691D] dark:text-[#7BC662] flex items-center justify-center">
                    <Icon className="w-5 h-5" />
                  </div>
                  <h3 className="font-bold text-base text-[#1A2B15] dark:text-white">
                    {item.title[lang]}
                  </h3>
                  <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-300 leading-relaxed">
                    {item.desc[lang]}
                  </p>
                </div>
              );
            })}
          </div>
        </section>
      </div>

      {/* 4. قسم مميزات المنظومة الرقمية */}
      <PlatformFeaturesSection />

      {/* 5. شريط دعوة للمزارعين والانتقال للمتجر */}
      <div className="max-w-7xl mx-auto px-margin pb-8">
        <div className="rounded-3xl bg-white dark:bg-[#122019] border border-[#DCE5D8] dark:border-emerald-900/40 p-6 sm:p-8 flex flex-col md:flex-row items-start md:items-center justify-between gap-5 shadow-xs text-start">
          <div className="space-y-1.5">
            <h3 className="font-headline-sm text-lg sm:text-xl font-bold text-[#1A2B15] dark:text-white">
              {isEnglish ? 'Are You a Coffee Grower or Cooperative?' : 'هل أنت مزارع بن أو تمثل تعاونية زراعية؟'}
            </h3>
            <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-300 max-w-xl">
              {isEnglish
                ? 'Join our verified growers network to certify your harvest and connect directly with specialty buyers.'
                : 'انضم إلى شبكة المزارعين الموثقين لتوثيق محصولك وعرضه مباشرة أمام المشترين والمحامص دون وسطاء.'}
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-3 w-full md:w-auto">
            <Link
              to="/farmers"
              className="flex-1 md:flex-none py-2.5 px-5 rounded-xl bg-[#31691D] hover:bg-[#255215] text-white text-xs sm:text-sm font-bold text-center transition-colors shadow-xs"
            >
              {isEnglish ? 'Farmer Service Portal' : 'بوابة خدمة المزارعين'}
            </Link>
            <Link
              to="/store"
              className="flex-1 md:flex-none py-2.5 px-5 rounded-xl bg-[#E9F2E4] hover:bg-[#DCE5D8] dark:bg-[#162820] dark:hover:bg-[#1f372c] text-[#31691D] dark:text-[#7BC662] text-xs sm:text-sm font-bold text-center transition-colors"
            >
              {isEnglish ? 'Visit Store' : 'تصفح المتجر'}
            </Link>
          </div>
        </div>
      </div>
    </div>
  );
}
