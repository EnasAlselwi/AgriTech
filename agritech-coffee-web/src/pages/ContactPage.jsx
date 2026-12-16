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
  AlertCircle,
  Send,
  Tag,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useSettings } from '../context/SettingsContext';
import { SITE_CONFIG } from '../config/siteConfig';
import { USE_MOCK_API, supportTicketsApi } from '../services/api';
import { DEFAULT_WHATSAPP_PHONE } from '../services/whatsapp';
import BotVerification from '../components/common/BotVerification';
import WhatsAppIcon from '../components/icons/WhatsAppIcon';

// قائمة تصنيفات الاستفسارات المتوافقة مع حقل issue_type في الخادم الخلفي
const SUPPORT_ISSUE_OPTIONS = [
  { id: 'marketplace', labelAr: 'استفسار عن السوق والتوريد', labelEn: 'Marketplace & Supply' },
  { id: 'product', labelAr: 'استفسار عن محصول محدد', labelEn: 'Product Inquiry' },
  { id: 'reservation_order', labelAr: 'متابعة طلب حجز', labelEn: 'Reservation Order' },
  { id: 'account', labelAr: 'الحساب وتسجيل الدخول', labelEn: 'Account Support' },
  { id: 'technical', labelAr: 'دعم تقني', labelEn: 'Technical Issue' },
  { id: 'other', labelAr: 'استفسار عام / أخرى', labelEn: 'General / Other' },
];

// صفحة تواصل معنا المستقلة: نموذج حفظ تذاكر الدعم في الخادم مع متابعة اختيارية عبر واتساب
// المدخلات: لا يوجد | المخرجات: واجهة التواصل والدعم الميداني
export default function ContactPage() {
  const { user, requireAuth } = useAuth();
  const { isEnglish } = useSettings();
  const lang = isEnglish ? 'en' : 'ar';

  // حقول نموذج التواصل المباشر وإرسال التذكرة (مع استخلاص قيم الحساب المسجل دون setState داخل useEffect)
  const [customName, setCustomName] = useState(null);
  const [customPhone, setCustomPhone] = useState(null);
  const [issueType, setIssueType] = useState('marketplace');
  const [subject, setSubject] = useState('');
  const [message, setMessage] = useState('');

  const defaultUserName = user
    ? (`${user.first_name || ''} ${user.last_name || ''}`.trim() || user.name || '')
    : '';
  const senderName = customName !== null ? customName : defaultUserName;
  const senderPhone = customPhone !== null ? customPhone : (user?.phone || '');

  // حالة التحقق البشري وإرسال التذكرة إلى الخادم الخلفي والنتائج
  const [isBotVerified, setIsBotVerified] = useState(false);
  const [resetTrigger, setResetTrigger] = useState(0);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [submitError, setSubmitError] = useState('');
  const [sentTicket, setSentTicket] = useState(null);
  const [followUpWhatsAppUrl, setFollowUpWhatsAppUrl] = useState('');

  // رابط محادثة واتساب المباشر للدعم الفوري
  const directWhatsAppUrl = `https://wa.me/${SITE_CONFIG.contact.whatsappNumber}?text=${encodeURIComponent(
    isEnglish
      ? `Hello, I would like to contact ${SITE_CONFIG.brand.name} support team.`
      : `السلام عليكم، أود التواصل مع فريق الدعم الميداني لمنصة ${SITE_CONFIG.brand.name}.`
  )}`;

  // بناء رابط واتساب اختياري لمتابعة التذكرة بعد حفظها في الخادم
  // المدخلات: بيانات التذكرة والنموذج | المخرجات: رابط wa.me جاهز للمتابعة الاختيارية
  const buildOptionalWhatsAppUrl = (ticketId) => {
    const selectedType = SUPPORT_ISSUE_OPTIONS.find((opt) => opt.id === issueType);
    const lines = [
      `*متابعة تذكرة دعم #${ticketId || '-'} - ${SITE_CONFIG.brand.name}*`,
      '---------------------------------------',
      selectedType ? `- التصنيف: ${isEnglish ? selectedType.labelEn : selectedType.labelAr}` : '',
      `- الاسم: ${senderName.trim()}`,
      `- رقم الهاتف: ${senderPhone.trim()}`,
      subject.trim() ? `- الموضوع: ${subject.trim()}` : '',
      `- الرسالة: ${message.trim()}`,
      '---------------------------------------',
    ].filter(Boolean);

    const cleanPhone = String(DEFAULT_WHATSAPP_PHONE).replace(/[^0-9]/g, '');
    return `https://wa.me/${cleanPhone}?text=${encodeURIComponent(lines.join('\n'))}`;
  };

  // تنفيذ إرسال التذكرة وحفظها في قاعدة البيانات عبر supportTicketsApi
  // المدخلات: لا يوجد | المخرجات: حفظ التذكرة وعرض الرقم المرجعي أو رسالة الخطأ
  const submitSupportTicket = async () => {
    setIsSubmitting(true);
    setSubmitError('');
    setSentTicket(null);

    try {
      const response = await supportTicketsApi.createTicket({
        issue_type: issueType,
        name: senderName,
        phone: senderPhone,
        subject,
        message,
      });

      const created = response?.data || null;
      const ticketId = created?.ticket_id ?? created?.id ?? '';

      setSentTicket(created || { ticket_id: ticketId || 'NEW' });
      setFollowUpWhatsAppUrl(buildOptionalWhatsAppUrl(ticketId));

      // إعادة ضبط حقول الرسالة والتحقق البشري بعد الحفظ الناجح
      setSubject('');
      setMessage('');
      setIsBotVerified(false);
      setResetTrigger((prev) => prev + 1);
    } catch (error) {
      setSubmitError(
        error?.message ||
          (isEnglish
            ? 'Unable to save your support ticket right now. Please try again.'
            : 'تعذر حفظ تذكرة الدعم في النظام حالياً. يرجى المحاولة مجدداً.')
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  // تحديث حالة التحقق البشري وإزالة تنبيه التحقق فور نجاح التأكيد
  // المدخلات: verified (قيمة منطقية) | المخرجات: لا يوجد
  const handleBotVerifyChange = (verified) => {
    setIsBotVerified(Boolean(verified));
    if (verified) {
      setSubmitError('');
    }
  };

  // معالجة إرسال النموذج: يعرض تنبيهاً عربياً واضحاً إذا لم يكتمل التحقق البشري ثم يحفظ التذكرة بالخادم
  // المدخلات: e (حدث إرسال النموذج) | المخرجات: لا يوجد
  const handleContactSubmit = (e) => {
    e.preventDefault();
    if (isSubmitting) return;

    if (!isBotVerified) {
      setSubmitError(
        isEnglish
          ? 'Please confirm that you are not a robot first.'
          : 'يرجى تأكيد أنك لست برنامج روبوت أولاً'
      );
      return;
    }

    if (!USE_MOCK_API) {
      requireAuth(
        submitSupportTicket,
        isEnglish
          ? 'Please sign in to save your support ticket and track its reference number.'
          : 'يرجى تسجيل الدخول بحسابك لحفظ تذكرة الدعم والحصول على رقمها المرجعي.'
      );
      return;
    }

    submitSupportTicket();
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

            {sentTicket && (
              <div className="mb-4 p-4 rounded-xl bg-[#E9F2E4] dark:bg-emerald-950/50 border border-[#31691D]/25 text-[#31691D] dark:text-[#7BC662] text-xs sm:text-sm space-y-2.5">
                <div className="flex items-start gap-2 font-semibold">
                  <CheckCircle2 className="w-4 h-4 shrink-0 mt-0.5" />
                  <span>
                    {isEnglish
                      ? `Your support ticket (#${sentTicket.ticket_id}) has been saved successfully.`
                      : `تم حفظ تذكرتك بنجاح في النظام بالرقم المرجعي (#${sentTicket.ticket_id}).`}
                  </span>
                </div>

                {followUpWhatsAppUrl && (
                  <div className="flex flex-wrap items-center gap-2 pt-1">
                    <a
                      href={followUpWhatsAppUrl}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-[#25D366] hover:bg-[#20bd5a] text-white text-xs font-bold transition-colors shadow-xs"
                    >
                      <WhatsAppIcon className="w-3.5 h-3.5 shrink-0" />
                      <span>{isEnglish ? 'Follow up via WhatsApp (Optional)' : 'المتابعة عبر واتساب (اختياري)'}</span>
                    </a>
                  </div>
                )}
              </div>
            )}

            {submitError && (
              <div className="mb-4 p-3.5 rounded-xl bg-red-50 dark:bg-red-950/40 border border-red-200 dark:border-red-900/50 text-red-700 dark:text-red-300 text-xs sm:text-sm font-semibold flex items-start gap-2">
                <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
                <span>{submitError}</span>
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
                    onChange={(e) => setCustomName(e.target.value)}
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
                    onChange={(e) => setCustomPhone(e.target.value)}
                    placeholder="770000000"
                    className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary text-start"
                  />
                </div>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
                <div className="space-y-1.5">
                  <label htmlFor="contact-issue-type" className="text-xs font-bold text-[#1A2B15] dark:text-gray-200 flex items-center gap-1.5">
                    <Tag className="w-3.5 h-3.5 text-[#31691D] dark:text-[#7BC662]" />
                    <span>{isEnglish ? 'Inquiry Category' : 'تصنيف الاستفسار'} *</span>
                  </label>
                  <select
                    id="contact-issue-type"
                    value={issueType}
                    onChange={(e) => setIssueType(e.target.value)}
                    className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary"
                  >
                    {SUPPORT_ISSUE_OPTIONS.map((opt) => (
                      <option key={opt.id} value={opt.id}>
                        {isEnglish ? opt.labelEn : opt.labelAr}
                      </option>
                    ))}
                  </select>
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
              <BotVerification onVerify={handleBotVerifyChange} resetTrigger={resetTrigger} />

              <button
                type="submit"
                disabled={isSubmitting}
                className="w-full py-3 px-4 rounded-xl bg-[#31691D] hover:bg-[#255215] text-white text-sm font-bold flex items-center justify-center gap-2 transition-all shadow-sm disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer"
              >
                <Send className="w-4 h-4 shrink-0" />
                <span>
                  {isSubmitting
                    ? (isEnglish ? 'Saving Ticket...' : 'جاري حفظ التذكرة...')
                    : (isEnglish ? 'Submit Support Ticket' : 'إرسال وحفظ التذكرة')}
                </span>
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
