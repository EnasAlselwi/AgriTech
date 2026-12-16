import { useState } from 'react';
import { Link } from 'react-router-dom';
import {
  MapPin,
  Phone,
  Mail,
  Clock,
  User,
  MessageSquareText,
  CheckCircle2,
  Sprout,
} from 'lucide-react';
import { useSettings } from '../context/SettingsContext';
import { SITE_CONFIG } from '../config/siteConfig';
import { DEFAULT_WHATSAPP_PHONE } from '../services/whatsapp';
import BotVerification from '../components/common/BotVerification';
import WhatsAppIcon from '../components/icons/WhatsAppIcon';

// صفحة تواصل معنا المستقلة: نموذج التواصل المباشر وبيانات الدعم الميداني
export default function ContactPage() {
  const { isEnglish } = useSettings();
  const lang = isEnglish ? 'en' : 'ar';

  // حقول نموذج التواصل المباشر
  const [senderName, setSenderName] = useState('');
  const [senderPhone, setSenderPhone] = useState('');
  const [subject, setSubject] = useState('');
  const [message, setMessage] = useState('');

  // حالة التحقق البشري وإشعار الإرسال
  const [isBotVerified, setIsBotVerified] = useState(false);
  const [resetTrigger, setResetTrigger] = useState(0);
  const [sentNotice, setSentNotice] = useState(false);

  // رابط محادثة واتساب المباشر للدعم الفوري
  const directWhatsAppUrl = `https://wa.me/${SITE_CONFIG.contact.whatsappNumber}?text=${encodeURIComponent(
    isEnglish
      ? `Hello, I would like to contact ${SITE_CONFIG.brand.name} support team.`
      : `السلام عليكم، أود التواصل مع فريق الدعم الميداني لمنصة ${SITE_CONFIG.brand.name}.`
  )}`;

  // إرسال رسالة التواصل عبر واتساب بصيغة منظمة بعد اجتياز التحقق البشري
  const handleContactSubmit = (e) => {
    e.preventDefault();
    if (!isBotVerified) return;

    const lines = [
      `*رسالة تواصل جديدة - ${SITE_CONFIG.brand.name}*`,
      '---------------------------------------',
      `- الاسم: ${senderName.trim()}`,
      `- رقم الهاتف: ${senderPhone.trim()}`,
      subject.trim() ? `- الموضوع: ${subject.trim()}` : '',
      `- الرسالة: ${message.trim()}`,
      '---------------------------------------',
    ].filter(Boolean);

    const cleanPhone = String(DEFAULT_WHATSAPP_PHONE).replace(/[^0-9]/g, '');
    window.open(
      `https://wa.me/${cleanPhone}?text=${encodeURIComponent(lines.join('\n'))}`,
      '_blank',
      'noopener,noreferrer'
    );

    setSenderName('');
    setSenderPhone('');
    setSubject('');
    setMessage('');
    setIsBotVerified(false);
    setResetTrigger((prev) => prev + 1);
    setSentNotice(true);
  };

  return (
    <div className="w-full py-space-lg bg-transparent min-h-[70vh]">
      <div className="max-w-7xl mx-auto px-margin space-y-8">
        {/* ترويسة صفحة التواصل */}
        <div className="text-start max-w-2xl space-y-2.5">
          <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-[#E9F2E4] dark:bg-[#31691D]/20 text-[#31691D] dark:text-[#7BC662] border border-[#31691D]/20 dark:border-[#7BC662]/30 text-xs font-bold">
            <Phone className="w-3.5 h-3.5" />
            <span>{isEnglish ? 'Direct Field Support' : 'تواصل معنا والدعم الميداني'}</span>
          </div>
          <h1 className="font-headline-lg text-2xl sm:text-3xl font-extrabold text-[#1A2B15] dark:text-white tracking-tight">
            {isEnglish ? 'Contact Our Team Directly' : 'تواصل مع فريقنا مباشرة'}
          </h1>
          <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-300 leading-relaxed">
            {isEnglish
              ? 'Have a question about Yemeni specialty coffee orders, wholesale supply, or farm sourcing? Reach out directly via the form or our field support channels.'
              : 'هل لديك استفسار حول طلبات البن المختص أو التوريد للكميات أو مصادر المحاصيل؟ تواصل معنا عبر النموذج المباشر أو قنوات الدعم الميداني أدناه.'}
          </p>
        </div>

        {/* الشبكة الثنائية: نموذج التواصل وبيانات الدعم الميداني */}
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
          {/* العمود الأول: نموذج التواصل المباشر */}
          <div className="lg:col-span-7 rounded-3xl bg-white dark:bg-[#122019] border border-[#DCE5D8] dark:border-emerald-900/40 p-5 sm:p-7 shadow-xs text-start">
            <h2 className="font-headline-sm text-lg font-bold text-[#1A2B15] dark:text-white mb-4">
              {isEnglish ? 'Send a Direct Message' : 'أرسل رسالة مباشرة'}
            </h2>

            {sentNotice && (
              <div className="mb-4 p-3.5 rounded-xl bg-[#E9F2E4] dark:bg-emerald-950/50 border border-[#31691D]/25 text-[#31691D] dark:text-[#7BC662] text-xs sm:text-sm font-semibold flex items-center gap-2">
                <CheckCircle2 className="w-4 h-4 shrink-0" />
                <span>
                  {isEnglish
                    ? 'Your inquiry has been prepared and opened in WhatsApp.'
                    : 'تم تجهيز رسالتك وفتح محادثة واتساب بنجاح.'}
                </span>
              </div>
            )}

            <form onSubmit={handleContactSubmit} className="space-y-4">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
                <div className="space-y-1.5">
                  <label htmlFor="contact-name" className="text-xs font-bold text-[#1A2B15] dark:text-gray-200 flex items-center gap-1.5">
                    <User className="w-3.5 h-3.5 text-[#31691D] dark:text-[#7BC662]" />
                    <span>{isEnglish ? 'Full Name' : 'الاسم الكامل'} *</span>
                  </label>
                  <input
                    id="contact-name"
                    type="text"
                    required
                    value={senderName}
                    onChange={(e) => setSenderName(e.target.value)}
                    placeholder={isEnglish ? 'Enter your name' : 'أدخل اسمك الكامل'}
                    className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary"
                  />
                </div>

                <div className="space-y-1.5">
                  <label htmlFor="contact-phone" className="text-xs font-bold text-[#1A2B15] dark:text-gray-200 flex items-center gap-1.5">
                    <Phone className="w-3.5 h-3.5 text-[#31691D] dark:text-[#7BC662]" />
                    <span>{isEnglish ? 'Phone / WhatsApp' : 'رقم الهاتف / الواتساب'} *</span>
                  </label>
                  <input
                    id="contact-phone"
                    type="tel"
                    required
                    dir="ltr"
                    value={senderPhone}
                    onChange={(e) => setSenderPhone(e.target.value)}
                    placeholder="770000000"
                    className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary text-start"
                  />
                </div>
              </div>

              <div className="space-y-1.5">
                <label htmlFor="contact-subject" className="text-xs font-bold text-[#1A2B15] dark:text-gray-200">
                  {isEnglish ? 'Subject (Optional)' : 'موضوع الاستفسار (اختياري)'}
                </label>
                <input
                  id="contact-subject"
                  type="text"
                  value={subject}
                  onChange={(e) => setSubject(e.target.value)}
                  placeholder={isEnglish ? 'e.g. Wholesale inquiry / Order support' : 'مثال: استفسار عن توريد محمصة أو متابعة طلب'}
                  className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary"
                />
              </div>

              <div className="space-y-1.5">
                <label htmlFor="contact-message" className="text-xs font-bold text-[#1A2B15] dark:text-gray-200 flex items-center gap-1.5">
                  <MessageSquareText className="w-3.5 h-3.5 text-[#31691D] dark:text-[#7BC662]" />
                  <span>{isEnglish ? 'Your Message' : 'نص الرسالة'} *</span>
                </label>
                <textarea
                  id="contact-message"
                  rows={4}
                  required
                  value={message}
                  onChange={(e) => setMessage(e.target.value)}
                  placeholder={isEnglish ? 'Write your inquiry or details here...' : 'اكتب تفاصيل استفسارك هنا...'}
                  className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary resize-none"
                />
              </div>

              {/* التحقق البشري الإلزامي */}
              <BotVerification onVerify={setIsBotVerified} resetTrigger={resetTrigger} />

              <button
                type="submit"
                disabled={!isBotVerified}
                className="w-full py-3 px-4 rounded-xl bg-[#31691D] hover:bg-[#255215] text-white text-sm font-bold flex items-center justify-center gap-2 transition-all shadow-sm disabled:opacity-40 disabled:cursor-not-allowed cursor-pointer"
              >
                <WhatsAppIcon className="w-4 h-4 shrink-0" />
                <span>{isEnglish ? 'Send Message via WhatsApp' : 'إرسال الرسالة عبر واتساب'}</span>
              </button>
            </form>
          </div>

          {/* العمود الثاني: بيانات الدعم الميداني والتواصل المباشر */}
          <aside className="lg:col-span-5 flex flex-col gap-5 text-start">
            <div className="rounded-3xl bg-white dark:bg-[#122019] border border-[#DCE5D8] dark:border-emerald-900/40 p-5 sm:p-6 shadow-xs space-y-4">
              <h2 className="font-headline-sm text-lg font-bold text-[#1A2B15] dark:text-white pb-3 border-b border-[#DCE5D8]/80 dark:border-emerald-900/30">
                {isEnglish ? 'Field Support Information' : 'بيانات الدعم الميداني المباشر'}
              </h2>

              <div className="space-y-3 text-sm">
                {/* الموقع */}
                <div className="p-3.5 rounded-2xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8]/70 dark:border-emerald-900/30 flex items-start gap-3">
                  <MapPin className="w-4 h-4 text-[#31691D] dark:text-[#7BC662] shrink-0 mt-0.5" />
                  <div>
                    <span className="block text-[11px] text-[#556650] dark:text-gray-400">
                      {isEnglish ? 'Location' : 'الموقع'}
                    </span>
                    <span className="font-bold text-[#1A2B15] dark:text-white">
                      {SITE_CONFIG.contact.location[lang]}
                    </span>
                  </div>
                </div>

                {/* أرقام التواصل */}
                <div className="p-3.5 rounded-2xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8]/70 dark:border-emerald-900/30 flex items-start gap-3">
                  <Phone className="w-4 h-4 text-[#31691D] dark:text-[#7BC662] shrink-0 mt-0.5" />
                  <div>
                    <span className="block text-[11px] text-[#556650] dark:text-gray-400 mb-1">
                      {isEnglish ? 'Phone Numbers' : 'أرقام التواصل المباشر'}
                    </span>
                    <div className="flex flex-col gap-1">
                      {(SITE_CONFIG.contact.phones || [SITE_CONFIG.contact.phone]).map((phoneNum, idx) => (
                        <a
                          key={idx}
                          href={`tel:${phoneNum.replace(/\s+/g, '')}`}
                          dir="ltr"
                          className="font-bold text-[#1A2B15] dark:text-white hover:text-[#31691D] dark:hover:text-[#7BC662] transition-colors text-start"
                        >
                          {phoneNum}
                        </a>
                      ))}
                    </div>
                  </div>
                </div>

                {/* البريد الإلكتروني */}
                <div className="p-3.5 rounded-2xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8]/70 dark:border-emerald-900/30 flex items-start gap-3">
                  <Mail className="w-4 h-4 text-[#31691D] dark:text-[#7BC662] shrink-0 mt-0.5" />
                  <div>
                    <span className="block text-[11px] text-[#556650] dark:text-gray-400">
                      {isEnglish ? 'Email' : 'البريد الإلكتروني'}
                    </span>
                    <a
                      href={`mailto:${SITE_CONFIG.contact.email}`}
                      dir="ltr"
                      className="font-semibold text-[#1A2B15] dark:text-white hover:text-[#31691D] dark:hover:text-[#7BC662] transition-colors"
                    >
                      {SITE_CONFIG.contact.email}
                    </a>
                  </div>
                </div>

                {/* ساعات العمل */}
                <div className="p-3.5 rounded-2xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8]/70 dark:border-emerald-900/30 flex items-start gap-3">
                  <Clock className="w-4 h-4 text-[#31691D] dark:text-[#7BC662] shrink-0 mt-0.5" />
                  <div>
                    <span className="block text-[11px] text-[#556650] dark:text-gray-400">
                      {isEnglish ? 'Working Hours' : 'أوقات العمل'}
                    </span>
                    <span className="font-semibold text-[#1A2B15] dark:text-white">
                      {SITE_CONFIG.contact.workingHours[lang]}
                    </span>
                  </div>
                </div>
              </div>

              {/* زر المحادثة الفورية عبر واتساب */}
              <a
                href={directWhatsAppUrl}
                target="_blank"
                rel="noopener noreferrer"
                className="w-full py-3 px-4 rounded-xl bg-[#25D366] hover:bg-[#20bd5a] text-white text-sm font-bold flex items-center justify-center gap-2 transition-colors shadow-sm"
              >
                <WhatsAppIcon className="w-4 h-4 shrink-0" />
                <span>{isEnglish ? 'Contact via WhatsApp' : 'التواصل عبر واتساب'}</span>
              </a>
            </div>

            {/* بطاقة توجيه المزارعين لبوابة المزارعين المستقلة */}
            <div className="rounded-3xl bg-[#E9F2E4]/70 dark:bg-[#122019] border border-[#31691D]/20 dark:border-emerald-900/40 p-5 flex items-center justify-between gap-4">
              <div className="flex items-start gap-3">
                <div className="w-10 h-10 rounded-xl bg-[#31691D] text-white flex items-center justify-center shrink-0">
                  <Sprout className="w-5 h-5" />
                </div>
                <div>
                  <h3 className="text-sm font-bold text-[#1A2B15] dark:text-white">
                    {isEnglish ? 'Farmers & Cooperatives' : 'بوابة المزارعين والتعاونيات'}
                  </h3>
                  <p className="text-xs text-[#556650] dark:text-gray-300 mt-0.5">
                    {isEnglish ? 'Register your coffee harvest directly.' : 'سجّل محصولك الزراعي للتوثيق والتسويق المباشر.'}
                  </p>
                </div>
              </div>
              <Link
                to="/farmers"
                className="px-3.5 py-2 rounded-xl bg-white dark:bg-[#162820] text-[#31691D] dark:text-[#7BC662] border border-[#31691D]/20 text-xs font-bold hover:bg-[#31691D] hover:text-white transition-colors shrink-0"
              >
                {isEnglish ? 'Open Portal' : 'فتح البوابة'}
              </Link>
            </div>
          </aside>
        </div>
      </div>
    </div>
  );
}
