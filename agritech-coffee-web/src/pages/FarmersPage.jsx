import { useState } from 'react';
import {
  Sprout,
  ShieldCheck,
  Award,
  Mountain,
  CheckCircle2,
  MapPin,
  User,
  Phone,
  FileText,
} from 'lucide-react';
import { useSettings } from '../context/SettingsContext';
import { SITE_CONFIG } from '../config/siteConfig';
import { DEFAULT_WHATSAPP_PHONE } from '../services/whatsapp';
import BotVerification from '../components/common/BotVerification';
import WhatsAppIcon from '../components/icons/WhatsAppIcon';

// صفحة بوابة المزارعين والتعاونيات الزراعية المستقلة لتوثيق المحاصيل والتسويق المباشر
export default function FarmersPage() {
  const { isEnglish } = useSettings();

  // بيانات نموذج تسجيل وتوثيق المزارع
  const [farmerName, setFarmerName] = useState('');
  const [farmLocation, setFarmLocation] = useState('');
  const [farmerPhone, setFarmerPhone] = useState('');
  const [cropNotes, setCropNotes] = useState('');

  // حالة التحقق البشري وإشعار الإرسال
  const [isBotVerified, setIsBotVerified] = useState(false);
  const [resetTrigger, setResetTrigger] = useState(0);
  const [submitted, setSubmitted] = useState(false);

  // معالجة إرسال نموذج المزارع وتوجيهه إلى واتساب بعد إتمام التحقق البشري
  const handleFarmerSubmit = (e) => {
    e.preventDefault();
    if (!isBotVerified) return;

    const messageLines = [
      `*طلب انضمام وتوثيق مزارع - ${SITE_CONFIG.brand.name}*`,
      '---------------------------------------',
      `- اسم المزارع / التعاونية: ${farmerName.trim()}`,
      `- المنطقة والموقع: ${farmLocation.trim()}`,
      `- رقم الهاتف: ${farmerPhone.trim()}`,
      cropNotes.trim() ? `- تفاصيل المحصول: ${cropNotes.trim()}` : '',
      '---------------------------------------',
      `*حالة التحقق البشري:* تم التحقق بنجاح (Verified Human)`,
    ].filter(Boolean);

    const cleanPhone = String(DEFAULT_WHATSAPP_PHONE).replace(/[^0-9]/g, '');
    window.open(
      `https://wa.me/${cleanPhone}?text=${encodeURIComponent(messageLines.join('\n'))}`,
      '_blank',
      'noopener,noreferrer'
    );

    setFarmerName('');
    setFarmLocation('');
    setFarmerPhone('');
    setCropNotes('');
    setIsBotVerified(false);
    setResetTrigger((prev) => prev + 1);
    setSubmitted(true);
  };

  return (
    <div className="w-full py-space-lg bg-transparent min-h-[70vh]">
      <div className="max-w-3xl mx-auto px-margin">
        <div className="rounded-3xl bg-white dark:bg-[#122019] border border-[#DCE5D8] dark:border-emerald-900/40 shadow-sm p-6 sm:p-8 text-start">
          {/* ترويسة بوابة المزارعين */}
          <div className="flex flex-col items-center text-center mb-6">
            <div className="w-14 h-14 rounded-2xl bg-[#31691D] text-white flex items-center justify-center shadow-md mb-3">
              <Sprout className="w-7 h-7" />
            </div>
            <h1 className="font-headline-md text-xl sm:text-2xl text-[#31691D] dark:text-[#7BC662] font-extrabold">
              {isEnglish ? 'Farmer & Cooperative Service Portal' : 'بوابة خدمة المزارعين والتعاونيات'}
            </h1>
            <span className="text-xs font-semibold text-[#556650] dark:text-gray-300 mt-1">
              {isEnglish ? 'Direct Farm Support & Crop Documentation' : 'دعم ميداني مباشر وتوثيق زراعي للمحاصيل'}
            </span>
            <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-300 mt-2 max-w-lg leading-relaxed">
              {isEnglish
                ? 'Highland terrace growers: Register your harvest to cup, certify, and market directly to specialty coffee buyers without middlemen.'
                : 'مزارعي المدرجات الجبلية: سجّل محصولك للفحص والتوثيق والتسويق المباشر لرواد القهوة المختصة دون وسطاء.'}
            </p>
          </div>

          {/* بطاقات الميزات الثلاث */}
          <div className="grid grid-cols-3 gap-3 mb-6">
            <div className="p-3 rounded-2xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8] dark:border-emerald-900/30 text-center flex flex-col items-center">
              <ShieldCheck className="w-5 h-5 text-[#31691D] dark:text-[#7BC662] mb-1.5" />
              <span className="text-xs font-bold text-[#1A2B15] dark:text-white">
                {isEnglish ? 'Fair Pricing' : 'تسعير عادل'}
              </span>
            </div>
            <div className="p-3 rounded-2xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8] dark:border-emerald-900/30 text-center flex flex-col items-center">
              <Award className="w-5 h-5 text-[#31691D] dark:text-[#7BC662] mb-1.5" />
              <span className="text-xs font-bold text-[#1A2B15] dark:text-white">
                {isEnglish ? 'Quality Grading' : 'تقييم معتمد'}
              </span>
            </div>
            <div className="p-3 rounded-2xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8] dark:border-emerald-900/30 text-center flex flex-col items-center">
              <Mountain className="w-5 h-5 text-[#31691D] dark:text-[#7BC662] mb-1.5" />
              <span className="text-xs font-bold text-[#1A2B15] dark:text-white">
                {isEnglish ? 'Field Guidance' : 'إرشاد ميداني'}
              </span>
            </div>
          </div>

          {submitted && (
            <div className="mb-5 p-3.5 rounded-xl bg-[#E9F2E4] dark:bg-emerald-950/50 border border-[#31691D]/25 text-[#31691D] dark:text-[#7BC662] text-xs sm:text-sm font-semibold flex items-center gap-2">
              <CheckCircle2 className="w-4 h-4 shrink-0" />
              <span>
                {isEnglish
                  ? 'Application prepared and opened in WhatsApp.'
                  : 'تم تجهيز طلب الانضمام وفتح محادثة واتساب بنجاح.'}
              </span>
            </div>
          )}

          {/* نموذج تسجيل وتوثيق محصول المزارع */}
          <form onSubmit={handleFarmerSubmit} className="space-y-4 mb-5">
            <div className="space-y-1.5">
              <label htmlFor="farmer-name" className="text-xs font-bold text-[#1A2B15] dark:text-gray-200 flex items-center gap-1.5">
                <User className="w-3.5 h-3.5 text-[#31691D] dark:text-[#7BC662]" />
                <span>{isEnglish ? 'Farmer / Cooperative Name' : 'اسم المزارع أو التعاونية'} *</span>
              </label>
              <input
                id="farmer-name"
                type="text"
                required
                value={farmerName}
                onChange={(e) => setFarmerName(e.target.value)}
                placeholder={isEnglish ? 'e.g. Al-Jabal Farm / Haraz' : 'مثال: مزرعة الجبل أو تعاونية حراز'}
                className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary"
              />
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
              <div className="space-y-1.5">
                <label htmlFor="farm-location" className="text-xs font-bold text-[#1A2B15] dark:text-gray-200 flex items-center gap-1.5">
                  <MapPin className="w-3.5 h-3.5 text-[#31691D] dark:text-[#7BC662]" />
                  <span>{isEnglish ? 'Terrace Region / Location' : 'المنطقة والموقع'} *</span>
                </label>
                <input
                  id="farm-location"
                  type="text"
                  required
                  value={farmLocation}
                  onChange={(e) => setFarmLocation(e.target.value)}
                  placeholder={isEnglish ? 'e.g. Haraz / Yafa / Ibb' : 'مثال: حراز، يافع، بني مطر، إب'}
                  className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary"
                />
              </div>

              <div className="space-y-1.5">
                <label htmlFor="farmer-phone" className="text-xs font-bold text-[#1A2B15] dark:text-gray-200 flex items-center gap-1.5">
                  <Phone className="w-3.5 h-3.5 text-[#31691D] dark:text-[#7BC662]" />
                  <span>{isEnglish ? 'WhatsApp Phone' : 'رقم الهاتف والواتساب'} *</span>
                </label>
                <input
                  id="farmer-phone"
                  type="tel"
                  required
                  dir="ltr"
                  value={farmerPhone}
                  onChange={(e) => setFarmerPhone(e.target.value)}
                  placeholder="770000000"
                  className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary text-start"
                />
              </div>
            </div>

            <div className="space-y-1.5">
              <label htmlFor="crop-notes" className="text-xs font-bold text-[#1A2B15] dark:text-gray-200 flex items-center gap-1.5">
                <FileText className="w-3.5 h-3.5 text-[#31691D] dark:text-[#7BC662]" />
                <span>{isEnglish ? 'Crop Details (Optional)' : 'تفاصيل المحصول أو الكمية (اختياري)'}</span>
              </label>
              <input
                id="crop-notes"
                type="text"
                value={cropNotes}
                onChange={(e) => setCropNotes(e.target.value)}
                placeholder={isEnglish ? 'e.g. Natural dried coffee, 500kg' : 'مثال: بن مجفف طبيعي، 500 كجم متوفرة للقطاف'}
                className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary"
              />
            </div>

            {/* التحقق البشري الإلزامي */}
            <BotVerification onVerify={setIsBotVerified} resetTrigger={resetTrigger} />

            {/* زر الإرسال عبر واتساب */}
            <button
              type="submit"
              disabled={!isBotVerified}
              className="w-full py-3 px-4 rounded-xl bg-[#31691D] hover:bg-[#255215] text-white text-sm font-bold flex items-center justify-center gap-2 transition-all shadow-md disabled:opacity-40 disabled:cursor-not-allowed cursor-pointer"
            >
              <WhatsAppIcon className="w-4 h-4 shrink-0" />
              <span>
                {isEnglish
                  ? 'Submit Farmer Application on WhatsApp'
                  : 'إرسال طلب الانضمام والتوثيق عبر واتساب'}
              </span>
            </button>
          </form>

          {/* خط الدعم الميداني المباشر */}
          <div className="pt-4 border-t border-[#DCE5D8] dark:border-emerald-900/30 flex items-center justify-between gap-2 text-xs text-[#556650] dark:text-gray-300">
            <span className="flex items-center gap-1.5 font-medium">
              <CheckCircle2 className="w-4 h-4 text-[#31691D] dark:text-[#7BC662] shrink-0" />
              <span>{isEnglish ? 'Field hotline support:' : 'خط الدعم الميداني المباشر:'}</span>
            </span>
            <a
              href={`tel:${SITE_CONFIG.contact.phone.replace(/\s+/g, '')}`}
              dir="ltr"
              className="font-bold text-[#31691D] dark:text-[#7BC662] hover:underline"
            >
              {SITE_CONFIG.contact.phone}
            </a>
          </div>
        </div>
      </div>
    </div>
  );
}
