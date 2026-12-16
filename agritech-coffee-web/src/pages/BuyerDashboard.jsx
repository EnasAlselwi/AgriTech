import { useState, useEffect } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import {
  Home,
  ChevronLeft,
  ChevronRight,
  Package,
  Clock,
  LogOut,
  Phone,
  Mail,
  MapPin,
  ShoppingBag,
  Edit3,
  User,
  Check,
  X,
  Heart,
  Trash2,
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { useCart } from '../context/CartContext';
import { useFavorites } from '../context/FavoritesContext';
import { useSettings } from '../context/SettingsContext';
import { mockOrders, mockProducts } from '../data/mockData';
import { openWhatsApp } from '../services/whatsapp';
import {
  USE_MOCK_API,
  ordersApi,
  formatApiOrder,
} from '../services/api';
import WhatsAppIcon from '../components/icons/WhatsAppIcon';

// صفحة حساب المشتري المبسطة: بطاقة بيانات العميل الأساسية وسجل الطلبات والحجوزات فقط
export default function BuyerDashboard({ onReturnToStore = () => {} }) {
  const { user, logout } = useAuth();
  const { addToCart } = useCart();
  const { favorites, favoritesCount, removeFavorite } = useFavorites();
  const { t, isEnglish } = useSettings();

  // حالة التبويب الرئيسي داخل لوحة المشتري: سجل الطلبات أو محاصيلي المفضلة
  const [activeSection, setActiveSection] = useState('orders');
  // معرّف المحصول المضاف للتو من المفضلة لإظهار تأكيد مرئي سريع على الزر
  const [addedFavoriteId, setAddedFavoriteId] = useState(null);

  // خريطة مطابقة حالات المعاملات مع الشارات النصية واللونية المتوافقة مع الوضعين النهاري والليلي
  const statusConfig = {
    pending: {
      label: t('dashboard.statusPending'),
      badgeClass: 'bg-amber-50 text-amber-800 border border-amber-200 dark:bg-amber-500/15 dark:text-amber-300 dark:border-amber-500/30',
      dotClass: 'bg-amber-500 dark:bg-amber-400',
    },
    confirmed: {
      label: t('dashboard.statusConfirmed'),
      badgeClass: 'bg-[#E9F2E4] text-[#31691D] border border-[#31691D]/20 dark:bg-emerald-500/15 dark:text-emerald-300 dark:border-emerald-500/30',
      dotClass: 'bg-[#31691D] dark:bg-emerald-400',
    },
    completed: {
      label: t('dashboard.statusCompleted'),
      badgeClass: 'bg-[#F4F7F2] text-[#1A2B15] border border-[#DCE5D8] dark:bg-white/10 dark:text-neutral-200 dark:border-white/15',
      dotClass: 'bg-[#31691D] dark:bg-emerald-400',
    },
  };

  // خريطة مطابقة أنواع المعاملات
  const typeConfig = {
    order: {
      label: t('dashboard.typeOrder'),
      badgeClass: 'bg-[#F4F7F2] text-[#556650] border border-[#DCE5D8] dark:bg-white/10 dark:text-neutral-200 dark:border-white/15',
    },
    reservation: {
      label: t('dashboard.typeReservation'),
      badgeClass: 'bg-[#E9F2E4] text-[#31691D] border border-[#31691D]/20 font-bold dark:bg-emerald-950/60 dark:text-[#7BC662] dark:border-emerald-500/30',
    },
  };

  // خريطة تبويبات التصفية السريعة لسجل الطلبات والحجوزات
  const filterTabs = [
    { id: 'all', label: t('dashboard.filterAll') },
    { id: 'orders', label: t('dashboard.filterOrders') },
    { id: 'reservations', label: t('dashboard.filterReservations') },
    { id: 'pending', label: t('dashboard.filterPending') },
    { id: 'confirmed', label: t('dashboard.filterConfirmed') },
    { id: 'completed', label: t('dashboard.filterCompleted') },
  ];

  // حالة فلترة المعاملات السريعة
  const [activeFilter, setActiveFilter] = useState('all');

  // حالة فتح نافذة تأكيد تسجيل الخروج
  const [isLogoutModalOpen, setIsLogoutModalOpen] = useState(false);

  // حالة تعديل بيانات العميل الأساسية
  const [isEditingProfile, setIsEditingProfile] = useState(false);

  // بيانات العميل الأساسية مع إمكانية تعديلها محلياً للجلسة الحالية
  const [profileDetails, setProfileDetails] = useState({
    name: user?.name || (isEnglish ? 'Website Guest' : 'زائر عبر الموقع'),
    email: user?.email || '',
    phone: user?.phone || user?.emailOrPhone || (isEnglish ? 'To be confirmed' : 'يُحدَّد عند التواصل'),
    address: user?.address || user?.city || (isEnglish ? 'To be confirmed' : 'يُحدَّد عند التواصل'),
  });

  // نموذج التعديل المؤقت لبيانات العميل
  const [tempDetails, setTempDetails] = useState({ ...profileDetails });

  // استخراج الحرف الأول لعرضه في الأفاتار عند عدم توفر صورة شخصية
  const displayName = profileDetails.name || user?.name || (isEnglish ? 'Website Guest' : 'زائر عبر الموقع');
  const displayEmail = profileDetails.email || user?.email || (isEnglish ? 'Not provided' : 'غير مضاف');
  const firstLetter = displayName.trim().charAt(0);
  const isRealName = Boolean(firstLetter) && !/^\d/.test(firstLetter) && firstLetter !== '+';

  // قائمة المعاملات الكاملة (في الوضع الحي تبدأ فارغة وتُجلب فقط من الخادم)
  const [orders, setOrders] = useState(() => {
    if (!USE_MOCK_API) {
      return [];
    }
    try {
      const saved = localStorage.getItem('agritech_coffee_orders');
      if (saved) {
        const parsed = JSON.parse(saved);
        if (Array.isArray(parsed) && parsed.length > 0) return parsed;
      }
    } catch {
      // الاعتماد على البيانات التجريبية الافتراضية
    }
    return mockOrders;
  });

  // جلب سجل طلبات المشتري من خادم Laravel عند تفعيل الوضع الحي
  useEffect(() => {
    if (USE_MOCK_API || !user) return;

    let isMounted = true;
    ordersApi
      .listOwn({ per_page: 50 })
      .then((res) => {
        if (!isMounted) return;
        const apiOrders = res?.data;
        if (Array.isArray(apiOrders)) {
          const formatted = apiOrders.map(formatApiOrder).filter(Boolean);
          setOrders(formatted);
        } else {
          setOrders([]);
        }
      })
      .catch((err) => {
        console.warn('تعذر جلب سجل الطلبات من خادم Laravel:', err?.message);
        if (isMounted) setOrders([]);
      });

    return () => {
      isMounted = false;
    };
  }, [user]);

  // الاستماع لتحديثات الطلبات الجديدة فور تسجيلها عبر السلة
  useEffect(() => {
    const handleOrdersUpdated = () => {
      if (!USE_MOCK_API) {
        if (user) {
          ordersApi
            .listOwn({ per_page: 50 })
            .then((res) => {
              const apiOrders = res?.data;
              if (Array.isArray(apiOrders)) {
                setOrders(apiOrders.map(formatApiOrder).filter(Boolean));
              }
            })
            .catch(() => {});
        }
        return;
      }

      try {
        const saved = localStorage.getItem('agritech_coffee_orders');
        if (saved) {
          const parsed = JSON.parse(saved);
          if (Array.isArray(parsed)) setOrders(parsed);
        }
      } catch {
        // تجاهل أخطاء التخزين المحلي
      }
    };

    window.addEventListener('orders_updated', handleOrdersUpdated);
    return () => window.removeEventListener('orders_updated', handleOrdersUpdated);
  }, [user]);

  // اشتقاق القائمة النشطة لضمان خلوها عند غياب جلسة مستخدم في الوضع الحي
  const activeOrders = !USE_MOCK_API && !user ? [] : orders;

  // تصفية المعاملات ديناميكياً بحسب الفلتر المختار
  const filteredOrders = activeOrders.filter((order) => {
    if (activeFilter === 'orders' && order.type !== 'order') return false;
    if (activeFilter === 'reservations' && order.type !== 'reservation') return false;
    if (activeFilter === 'pending' && order.status !== 'pending') return false;
    if (activeFilter === 'confirmed' && order.status !== 'confirmed') return false;
    if (activeFilter === 'completed' && order.status !== 'completed') return false;
    return true;
  });

  // دالة المتابعة الفورية عبر واتساب لمعاملة معينة باستخدام بيانات العميل الحالية
  const handleWhatsAppInquiry = (order) => {
    openWhatsApp(order, {
      name: profileDetails.name,
      phone: profileDetails.phone,
      city: profileDetails.address,
      isEnglish,
    });
  };

  // دالة فتح وضع التعديل ومزامنة الحقول المؤقتة
  const handleStartEdit = () => {
    setTempDetails({ ...profileDetails });
    setIsEditingProfile(true);
  };

  // دالة حفظ بيانات العميل المعدلة
  const handleSaveProfileDetails = (e) => {
    e.preventDefault();
    setProfileDetails({ ...tempDetails });
    setIsEditingProfile(false);
  };

  // دالة تأكيد تسجيل الخروج والعودة إلى واجهة المتجر
  const handleConfirmLogout = () => {
    setIsLogoutModalOpen(false);
    logout();
    onReturnToStore();
  };

  const NavArrow = isEnglish ? ChevronRight : ChevronLeft;

  return (
    <div className="w-full bg-surface min-h-screen text-start">
      <div className="max-w-7xl mx-auto px-margin py-space-lg flex flex-col gap-space-lg">
        {/* 1. شريط المسار والعودة السريعة إلى المتجر */}
        <nav className="flex flex-wrap items-center justify-between gap-3 text-on-surface-variant font-label-md text-label-md">
          <div className="flex items-center gap-space-xs">
            <button
              type="button"
              onClick={onReturnToStore}
              className="hover:text-primary transition-colors flex items-center gap-1 cursor-pointer"
            >
              <Home className="w-4 h-4" />
              <span>{t('dashboard.breadcrumbHome')}</span>
            </button>
            <NavArrow className="w-4 h-4 text-outline-variant" />
            <span className="text-primary font-bold">{t('dashboard.breadcrumbCurrent')}</span>
          </div>

          <button
            type="button"
            onClick={onReturnToStore}
            className="inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-xl bg-white dark:bg-[#122019] hover:bg-[#E9F2E4] dark:hover:bg-[#162820] border border-[#DCE5D8] dark:border-emerald-900/40 text-primary dark:text-[#7BC662] font-label-sm text-xs font-bold transition-all cursor-pointer shadow-2xs"
          >
            <ShoppingBag className="w-3.5 h-3.5" />
            <span>{t('dashboard.returnToStore')}</span>
          </button>
        </nav>

        {/* 2. الشبكة المبسطة من جزأين فقط: بطاقة بيانات العميل وسجل طلباتي وحجوزاتي */}
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
          {/* الجزء الأول (4 من 12): بطاقة بيانات العميل الأساسية */}
          <aside className="lg:col-span-4">
            <div className="rounded-2xl bg-white dark:bg-[#122019] p-5 sm:p-6 shadow-xs border border-[#DCE5D8] dark:border-emerald-900/40 flex flex-col gap-5">
              {/* ترويسة بطاقة العميل مع الأفاتار وزر التعديل */}
              <div className="flex items-center justify-between gap-3 pb-4 border-b border-[#DCE5D8]/80 dark:border-emerald-900/30">
                <div className="flex items-center gap-3 min-w-0">
                  <div className="w-12 h-12 rounded-2xl bg-[#31691D] flex items-center justify-center text-white shadow-xs overflow-hidden shrink-0">
                    {user?.avatar ? (
                      <img src={user.avatar} alt={displayName} className="w-full h-full object-cover" />
                    ) : isRealName ? (
                      <span className="font-headline-sm text-lg font-bold">{firstLetter}</span>
                    ) : (
                      <User className="w-6 h-6" />
                    )}
                  </div>
                  <div className="flex flex-col min-w-0">
                    <h1 className="font-headline-sm text-base sm:text-lg text-[#1A2B15] dark:text-white font-bold truncate">
                      {displayName}
                    </h1>
                    <span className="text-xs text-[#556650] dark:text-gray-400">
                      {isEnglish ? 'Customer Profile' : 'بيانات العميل الأساسية'}
                    </span>
                  </div>
                </div>

                {!isEditingProfile && (
                  <button
                    type="button"
                    onClick={handleStartEdit}
                    className="inline-flex items-center gap-1 px-2.5 py-1.5 rounded-xl bg-[#F4F7F2] hover:bg-[#E9F2E4] dark:bg-[#162820] dark:hover:bg-[#1f372c] text-[#31691D] dark:text-[#7BC662] text-xs font-bold transition-colors cursor-pointer shrink-0"
                  >
                    <Edit3 className="w-3.5 h-3.5" />
                    <span>{t('dashboard.editBtn')}</span>
                  </button>
                )}
              </div>

              {/* عرض أو تعديل بيانات العميل: الاسم، البريد الإلكتروني، رقم الهاتف، وعنوان التوصيل */}
              {isEditingProfile ? (
                <form onSubmit={handleSaveProfileDetails} className="flex flex-col gap-3.5">
                  <div>
                    <label className="block text-xs font-bold text-[#1A2B15] dark:text-gray-200 mb-1" htmlFor="profile-name">
                      {t('dashboard.buyerNameField')}
                    </label>
                    <input
                      id="profile-name"
                      type="text"
                      required
                      value={tempDetails.name}
                      onChange={(e) => setTempDetails({ ...tempDetails, name: e.target.value })}
                      className="w-full text-sm px-3 py-2 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary"
                    />
                  </div>

                  <div>
                    <label className="block text-xs font-bold text-[#1A2B15] dark:text-gray-200 mb-1" htmlFor="profile-email">
                      {isEnglish ? 'Email Address' : 'البريد الإلكتروني'}
                    </label>
                    <input
                      id="profile-email"
                      type="email"
                      dir="ltr"
                      value={tempDetails.email}
                      onChange={(e) => setTempDetails({ ...tempDetails, email: e.target.value })}
                      placeholder="name@example.com"
                      className="w-full text-sm px-3 py-2 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary text-start"
                    />
                  </div>

                  <div>
                    <label className="block text-xs font-bold text-[#1A2B15] dark:text-gray-200 mb-1" htmlFor="profile-phone">
                      {t('dashboard.whatsappPhoneField')}
                    </label>
                    <input
                      id="profile-phone"
                      type="tel"
                      required
                      dir="ltr"
                      value={tempDetails.phone}
                      onChange={(e) => setTempDetails({ ...tempDetails, phone: e.target.value })}
                      className="w-full text-sm px-3 py-2 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary text-start"
                    />
                  </div>

                  <div>
                    <label className="block text-xs font-bold text-[#1A2B15] dark:text-gray-200 mb-1" htmlFor="profile-address">
                      {t('dashboard.addressField')}
                    </label>
                    <input
                      id="profile-address"
                      type="text"
                      required
                      value={tempDetails.address}
                      onChange={(e) => setTempDetails({ ...tempDetails, address: e.target.value })}
                      className="w-full text-sm px-3 py-2 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/50 bg-[#F4F7F2] dark:bg-[#162820] text-[#1A2B15] dark:text-white focus:outline-none focus:border-primary"
                    />
                  </div>

                  <div className="flex items-center gap-2 pt-1">
                    <button
                      type="submit"
                      className="flex-1 py-2.5 px-3 rounded-xl bg-[#31691D] hover:bg-[#255215] text-white text-xs font-bold flex items-center justify-center gap-1.5 transition-colors cursor-pointer"
                    >
                      <Check className="w-4 h-4" />
                      <span>{t('dashboard.saveChangesBtn')}</span>
                    </button>
                    <button
                      type="button"
                      onClick={() => setIsEditingProfile(false)}
                      className="py-2.5 px-3 rounded-xl bg-[#F4F7F2] hover:bg-[#DCE5D8] dark:bg-[#162820] dark:hover:bg-[#1f372c] text-[#556650] dark:text-gray-300 text-xs font-bold flex items-center justify-center gap-1 transition-colors cursor-pointer"
                    >
                      <X className="w-4 h-4" />
                      <span>{t('dashboard.cancel')}</span>
                    </button>
                  </div>
                </form>
              ) : (
                <div className="flex flex-col gap-3 text-sm">
                  {/* الاسم */}
                  <div className="p-3 rounded-xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8]/70 dark:border-emerald-900/30 flex items-start gap-2.5">
                    <User className="w-4 h-4 text-[#31691D] dark:text-[#7BC662] shrink-0 mt-0.5" />
                    <div className="flex flex-col min-w-0">
                      <span className="text-[11px] text-[#556650] dark:text-gray-400">
                        {t('dashboard.buyerNameField')}
                      </span>
                      <span className="font-bold text-[#1A2B15] dark:text-white truncate">
                        {displayName}
                      </span>
                    </div>
                  </div>

                  {/* البريد الإلكتروني */}
                  <div className="p-3 rounded-xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8]/70 dark:border-emerald-900/30 flex items-start gap-2.5">
                    <Mail className="w-4 h-4 text-[#31691D] dark:text-[#7BC662] shrink-0 mt-0.5" />
                    <div className="flex flex-col min-w-0">
                      <span className="text-[11px] text-[#556650] dark:text-gray-400">
                        {isEnglish ? 'Email Address' : 'البريد الإلكتروني'}
                      </span>
                      <span className="font-semibold text-[#1A2B15] dark:text-white truncate" dir="ltr">
                        {displayEmail}
                      </span>
                    </div>
                  </div>

                  {/* رقم الهاتف */}
                  <div className="p-3 rounded-xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8]/70 dark:border-emerald-900/30 flex items-start gap-2.5">
                    <Phone className="w-4 h-4 text-[#31691D] dark:text-[#7BC662] shrink-0 mt-0.5" />
                    <div className="flex flex-col min-w-0">
                      <span className="text-[11px] text-[#556650] dark:text-gray-400">
                        {t('dashboard.whatsappPhoneField')}
                      </span>
                      <span className="font-bold text-[#1A2B15] dark:text-white" dir="ltr">
                        {profileDetails.phone}
                      </span>
                    </div>
                  </div>

                  {/* عنوان التوصيل */}
                  <div className="p-3 rounded-xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8]/70 dark:border-emerald-900/30 flex items-start gap-2.5">
                    <MapPin className="w-4 h-4 text-[#31691D] dark:text-[#7BC662] shrink-0 mt-0.5" />
                    <div className="flex flex-col min-w-0">
                      <span className="text-[11px] text-[#556650] dark:text-gray-400">
                        {t('dashboard.addressField')}
                      </span>
                      <span className="font-semibold text-[#1A2B15] dark:text-white leading-snug">
                        {profileDetails.address}
                      </span>
                    </div>
                  </div>
                </div>
              )}

              {/* زر تسجيل الخروج في أسفل البطاقة */}
              <div className="pt-3 border-t border-[#DCE5D8]/80 dark:border-emerald-900/30">
                <button
                  type="button"
                  onClick={() => setIsLogoutModalOpen(true)}
                  className="w-full py-2.5 px-3.5 rounded-xl text-error hover:bg-error-container/50 transition-colors text-xs sm:text-sm font-bold flex items-center justify-center gap-2 cursor-pointer"
                >
                  <LogOut className="w-4 h-4" />
                  <span>{t('dashboard.logout')}</span>
                </button>
              </div>
            </div>
          </aside>

          {/* الجزء الثاني (8 من 12): سجل طلباتي وحجوزاتي ومحاصيلي المفضلة */}
          <main className="lg:col-span-8 flex flex-col gap-5">
            {/* شريط التبديل الخفيف بين سجل الطلبات وقسم محاصيلي المفضلة */}
            <div className="inline-flex items-center gap-1.5 self-start p-1 rounded-xl bg-white dark:bg-[#122019] border border-[#DCE5D8] dark:border-emerald-900/40 shadow-xs">
              <button
                type="button"
                onClick={() => setActiveSection('orders')}
                className={`inline-flex items-center gap-2 px-3.5 py-2 rounded-lg text-xs sm:text-sm font-semibold transition-all cursor-pointer ${
                  activeSection === 'orders'
                    ? 'bg-[#31691D] text-white shadow-xs'
                    : 'text-[#556650] dark:text-gray-300 hover:bg-[#F4F7F2] dark:hover:bg-[#162820]'
                }`}
              >
                <Package className="w-4 h-4" />
                <span>{t('dashboard.historyTitle')}</span>
              </button>

              <button
                type="button"
                onClick={() => setActiveSection('favorites')}
                className={`inline-flex items-center gap-2 px-3.5 py-2 rounded-lg text-xs sm:text-sm font-semibold transition-all cursor-pointer ${
                  activeSection === 'favorites'
                    ? 'bg-[#31691D] text-white shadow-xs'
                    : 'text-[#556650] dark:text-gray-300 hover:bg-[#F4F7F2] dark:hover:bg-[#162820]'
                }`}
              >
                <Heart className={`w-4 h-4 ${activeSection === 'favorites' ? 'fill-current' : 'text-[#C23B2B]'}`} />
                <span>{isEnglish ? 'My Favorite Crops' : 'محاصيلي المفضلة'}</span>
                <span
                  className={`px-1.5 py-0.5 rounded-full text-[11px] font-bold leading-none ${
                    activeSection === 'favorites'
                      ? 'bg-white/20 text-white'
                      : 'bg-[#E9F2E4] text-[#31691D] dark:bg-emerald-900/50 dark:text-[#7BC662]'
                  }`}
                >
                  {favoritesCount}
                </span>
              </button>
            </div>

            {activeSection === 'favorites' ? (
              <section className="flex flex-col gap-4">
                {/* ترويسة قسم محاصيلي المفضلة */}
                <div>
                  <h2 className="font-headline-sm text-lg sm:text-xl text-[#1A2B15] dark:text-white font-bold">
                    {isEnglish ? 'My Favorite Crops' : 'محاصيلي المفضلة'}
                  </h2>
                  <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-400 mt-0.5">
                    {isEnglish
                      ? 'Saved crops ready to add to your cart or manage at any time.'
                      : 'المحاصيل التي قمت بحفظها لسهولة طلبها وإضافتها للسلة في أي وقت.'}
                  </p>
                </div>

                {favorites.length > 0 ? (
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
                    {favorites.map((favProduct) => {
                      const favId = favProduct.product_id ?? favProduct.id;
                      const favName = isEnglish
                        ? (favProduct.name_en || favProduct.name)
                        : (favProduct.name || favProduct.name_en);
                      const favOrigin = isEnglish
                        ? (favProduct.origin_en || favProduct.origin)
                        : (favProduct.origin || favProduct.origin_en);
                      const favCurrency = favProduct.currency === 'YER' ? 'YER' : 'USD';
                      const favPriceText = favCurrency === 'YER'
                        ? `${Math.round(Number(favProduct.price || 0)).toLocaleString()} ${t('product.yerUnit')}`
                        : `$${Number(favProduct.price || 0).toFixed(2)}`;
                      const isJustAdded = addedFavoriteId === favId;

                      return (
                        <div
                          key={favId}
                          className="rounded-2xl bg-white dark:bg-[#122019] p-4 border border-[#DCE5D8] dark:border-emerald-900/40 shadow-xs flex flex-col gap-3.5 justify-between text-start"
                        >
                          <div className="flex items-center gap-3">
                            <img
                              src={favProduct.image_url || '/images/coffee-1.jpg'}
                              alt={favName}
                              className="w-16 h-16 rounded-xl object-cover shrink-0 bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8]/70 dark:border-emerald-900/30"
                            />
                            <div className="min-w-0 flex-1 space-y-1">
                              <h3 className="text-sm font-bold text-[#1A2B15] dark:text-white truncate">
                                {favName}
                              </h3>
                              {favOrigin && (
                                <p className="text-xs text-[#556650] dark:text-gray-400 flex items-center gap-1 truncate">
                                  <MapPin className="w-3 h-3 text-[#31691D] dark:text-[#7BC662] shrink-0" />
                                  <span className="truncate">{favOrigin}</span>
                                </p>
                              )}
                              <p className="text-sm font-bold text-[#31691D] dark:text-[#7BC662]">
                                {favPriceText}
                              </p>
                            </div>
                          </div>

                          <div className="flex items-center gap-2 pt-2 border-t border-[#DCE5D8]/70 dark:border-emerald-900/30">
                            <button
                              type="button"
                              onClick={() => {
                                addToCart(favProduct, 1, { openDrawer: true });
                                setAddedFavoriteId(favId);
                                setTimeout(() => setAddedFavoriteId(null), 1500);
                              }}
                              className={`flex-1 inline-flex items-center justify-center gap-1.5 px-3 py-2 rounded-xl text-xs font-semibold transition-all cursor-pointer ${
                                isJustAdded
                                  ? 'bg-[#255215] text-white'
                                  : 'bg-[#31691D] hover:bg-[#255215] text-white'
                              }`}
                            >
                              {isJustAdded ? <Check className="w-3.5 h-3.5" /> : <ShoppingBag className="w-3.5 h-3.5" />}
                              <span>
                                {isJustAdded
                                  ? (isEnglish ? 'Added!' : 'تمت الإضافة!')
                                  : (isEnglish ? 'Add to Cart' : 'إضافة للسلة')}
                              </span>
                            </button>

                            <button
                              type="button"
                              onClick={() => removeFavorite(favId)}
                              aria-label={isEnglish ? 'Remove from favorites' : 'إزالة من المفضلة'}
                              className="inline-flex items-center justify-center gap-1 px-3 py-2 rounded-xl border border-[#DCE5D8] dark:border-emerald-900/40 bg-[#F4F7F2] hover:bg-[#FFF3F1] hover:border-[#C23B2B]/30 text-[#556650] hover:text-[#C23B2B] dark:bg-[#162820] dark:text-gray-300 dark:hover:text-red-300 text-xs font-semibold transition-colors cursor-pointer"
                            >
                              <Trash2 className="w-3.5 h-3.5" />
                              <span>{isEnglish ? 'Remove' : 'إزالة'}</span>
                            </button>
                          </div>
                        </div>
                      );
                    })}
                  </div>
                ) : (
                  <div className="rounded-2xl bg-white dark:bg-[#122019] p-10 sm:p-14 text-center flex flex-col items-center gap-3 border border-[#DCE5D8] dark:border-emerald-900/40 shadow-xs">
                    <div className="w-14 h-14 rounded-2xl bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8] dark:border-emerald-900/40 flex items-center justify-center text-[#C23B2B]">
                      <Heart className="w-6 h-6" />
                    </div>
                    <h3 className="font-headline-sm text-lg text-[#1A2B15] dark:text-white font-bold">
                      {isEnglish ? 'No favorite crops yet' : 'لا توجد محاصيل محفوظة في المفضلة بعد'}
                    </h3>
                    <p className="font-body-md text-sm text-[#556650] dark:text-gray-400 max-w-sm">
                      {isEnglish
                        ? 'Tap the heart icon on any crop card in the store to save it here for quick ordering.'
                        : 'اضغط على أيقونة القلب في أي محصول بالمتجر لحفظه هنا والوصول إليه بسرعة.'}
                    </p>
                    <button
                      type="button"
                      onClick={onReturnToStore}
                      className="mt-1 px-5 py-2.5 rounded-xl bg-[#31691D] hover:bg-[#255215] text-white text-xs sm:text-sm font-semibold transition-colors cursor-pointer"
                    >
                      {isEnglish ? 'Browse Store' : 'تصفح المحاصيل'}
                    </button>
                  </div>
                )}
              </section>
            ) : (
              <>
            {/* ترويسة السجل وأزرار التصفية السريعة */}
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
              <div>
                <h2 className="font-headline-sm text-lg sm:text-xl text-[#1A2B15] dark:text-white font-bold">
                  {t('dashboard.historyTitle')}
                </h2>
                <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-400 mt-0.5">
                  {t('dashboard.historyDesc')}
                </p>
              </div>

              {/* أزرار التصفية */}
              <div className="flex items-center gap-1.5 flex-wrap">
                {filterTabs.map((tab) => {
                  const isSelected = activeFilter === tab.id;
                  return (
                    <button
                      key={tab.id}
                      type="button"
                      onClick={() => setActiveFilter(tab.id)}
                      className={`px-3 py-1.5 rounded-full text-xs font-semibold transition-all cursor-pointer ${
                        isSelected
                          ? 'bg-[#31691D] text-white shadow-xs font-bold'
                          : 'bg-white dark:bg-[#122019] border border-[#DCE5D8] dark:border-emerald-900/40 text-[#556650] dark:text-gray-300 hover:bg-[#E9F2E4] dark:hover:bg-[#162820]'
                      }`}
                    >
                      {tab.label}
                    </button>
                  );
                })}
              </div>
            </div>

            {/* قائمة بطاقات الطلبات والحجوزات المبسطة */}
            <div className="flex flex-col gap-3.5">
              <AnimatePresence mode="popLayout">
                {filteredOrders.map((order) => {
                  const statusInfo = statusConfig[order.status] || statusConfig.pending;
                  const typeInfo = typeConfig[order.type] || typeConfig.order;
                  const firstItem = order.items && order.items[0];
                  const extraItemsCount = Array.isArray(order.items) && order.items.length > 1
                    ? order.items.length - 1
                    : 0;

                  const matchedProduct = USE_MOCK_API
                    ? (mockProducts.find((p) => p.id === (firstItem?.product_id || 1)) || mockProducts[0])
                    : {
                        name: firstItem?.name || (isEnglish ? 'Coffee Reservation' : 'محصول محجوز'),
                        name_en: firstItem?.name_en || firstItem?.name || 'Coffee Reservation',
                        image_url: firstItem?.image_url || '/images/coffee-1.jpg',
                      };

                  const matchedName = isEnglish
                    ? (firstItem?.name_en || matchedProduct.name_en || firstItem?.name || matchedProduct.name)
                    : (firstItem?.name || matchedProduct.name);

                  const totalQuantity = Array.isArray(order.items) && order.items.length > 0
                    ? order.items.reduce((sum, item) => sum + Number(item.quantity || 1), 0)
                    : 1;

                  return (
                    <motion.div
                      key={order.id}
                      layout
                      initial={{ opacity: 0, y: 12 }}
                      animate={{ opacity: 1, y: 0 }}
                      exit={{ opacity: 0, scale: 0.97 }}
                      transition={{ duration: 0.22 }}
                      className="rounded-2xl bg-white dark:bg-[#122019] p-4 sm:p-5 shadow-xs hover:shadow-md border border-[#DCE5D8] dark:border-emerald-900/40 flex flex-col gap-4 transition-all text-start"
                    >
                      {/* الشريط العلوي: رقم الطلب، التاريخ، النوع، والحالة */}
                      <div className="flex flex-wrap items-center justify-between gap-2 pb-3 border-b border-[#DCE5D8]/70 dark:border-emerald-900/30">
                        <div className="flex items-center gap-2.5 flex-wrap">
                          <span className="text-sm font-bold text-[#31691D] dark:text-[#7BC662]" dir="ltr">
                            #{order.id}
                          </span>
                          <span className="text-xs text-[#556650] dark:text-gray-400 flex items-center gap-1">
                            <Clock className="w-3.5 h-3.5" />
                            <span>{order.created_at}</span>
                          </span>
                          <span className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-[11px] font-semibold ${typeInfo.badgeClass}`}>
                            {typeInfo.label}
                          </span>
                        </div>

                        {/* شارة الحالة */}
                        <div className={`inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-xs font-bold ${statusInfo.badgeClass}`}>
                          <span className={`w-2 h-2 rounded-full ${statusInfo.dotClass}`} />
                          <span>{statusInfo.label}</span>
                        </div>
                      </div>

                      {/* المحتوى المبسط: صورة واسم المحصول والكمية + زر المتابعة عبر واتساب */}
                      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                        <div className="flex items-center gap-3.5 min-w-0">
                          <div className="w-16 h-16 rounded-xl overflow-hidden shrink-0 bg-[#F4F7F2] dark:bg-[#162820] border border-[#DCE5D8] dark:border-emerald-900/40">
                            <img
                              src={matchedProduct.image_url}
                              alt={matchedName}
                              className="w-full h-full object-cover"
                            />
                          </div>

                          <div className="flex flex-col gap-1 min-w-0">
                            <h3 className="text-sm sm:text-base font-bold text-[#1A2B15] dark:text-white truncate">
                              {matchedName}
                              {extraItemsCount > 0 && (
                                <span className="text-xs font-semibold text-[#556650] dark:text-gray-400 ms-1.5">
                                  (+{extraItemsCount})
                                </span>
                              )}
                            </h3>

                            <div className="flex flex-wrap items-center gap-3 text-xs text-[#556650] dark:text-gray-300">
                              <span className="inline-flex items-center gap-1">
                                <Package className="w-3.5 h-3.5 text-[#31691D] dark:text-[#7BC662]" />
                                <span>
                                  {t('dashboard.quantityLabel')}{' '}
                                  <strong className="text-[#1A2B15] dark:text-white">
                                    {totalQuantity} {t('dashboard.quantityUnit')}
                                  </strong>
                                </span>
                              </span>
                              <span className="font-bold text-[#31691D] dark:text-[#7BC662]" dir="ltr">
                                {order.currency === 'YER'
                                  ? `${Math.round(Number(order.total_price || 0)).toLocaleString()} ${t('product.yerUnit')}`
                                  : `$${Number(order.total_price_usd ?? order.total_price ?? 0).toFixed(2)}`}
                                {order.currency === 'USD' && order.total_price_yer !== null && order.total_price_yer !== undefined
                                  ? ` (${Math.round(Number(order.total_price_yer)).toLocaleString()} ${t('product.yerUnit')})`
                                  : ''}
                              </span>
                            </div>
                          </div>
                        </div>

                        {/* زر المتابعة عبر واتساب باستخدام الأيقونة الرسمية */}
                        <button
                          type="button"
                          onClick={() => handleWhatsAppInquiry(order)}
                          className="w-full sm:w-auto px-4 py-2.5 rounded-xl bg-[#31691D] hover:bg-[#255215] text-white text-xs sm:text-sm font-bold flex items-center justify-center gap-2 transition-all shadow-xs active:scale-98 cursor-pointer shrink-0"
                        >
                          <WhatsAppIcon className="w-4 h-4 shrink-0" />
                          <span>{t('dashboard.followUpWhatsApp')}</span>
                        </button>
                      </div>
                    </motion.div>
                  );
                })}
              </AnimatePresence>

              {/* حالة عدم وجود معاملات مطابقة */}
              {filteredOrders.length === 0 && (
                <div className="py-12 text-center flex flex-col items-center justify-center gap-3 bg-white dark:bg-[#122019] rounded-2xl border border-[#DCE5D8] dark:border-emerald-900/40 p-6">
                  <Package className="w-11 h-11 text-[#556650]/50 dark:text-gray-500" />
                  <p className="font-headline-sm text-[#1A2B15] dark:text-white font-semibold">
                    {t('dashboard.noHistoryTitle')}
                  </p>
                  {activeFilter !== 'all' && (
                    <button
                      type="button"
                      onClick={() => setActiveFilter('all')}
                      className="text-[#31691D] dark:text-[#7BC662] font-bold hover:underline cursor-pointer text-sm"
                    >
                      {t('dashboard.viewAllTransactions')}
                    </button>
                  )}
                </div>
              )}
            </div>
              </>
            )}
          </main>
        </div>
      </div>

      {/* نافذة تأكيد تسجيل الخروج المنبثقة */}
      <AnimatePresence>
        {isLogoutModalOpen && (
          <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
            <motion.div
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              onClick={() => setIsLogoutModalOpen(false)}
              className="fixed inset-0 bg-black/45 backdrop-blur-sm"
            />

            <motion.div
              initial={{ scale: 0.95, opacity: 0, y: 15 }}
              animate={{ scale: 1, opacity: 1, y: 0 }}
              exit={{ scale: 0.95, opacity: 0, y: 15 }}
              className="relative w-full max-w-md rounded-2xl bg-white dark:bg-[#122019] p-6 shadow-2xl flex flex-col gap-4 text-start border border-[#DCE5D8] dark:border-emerald-900/40 z-10"
            >
              <div className="w-12 h-12 rounded-xl bg-error-container text-error flex items-center justify-center shadow-xs">
                <LogOut className="w-6 h-6" />
              </div>

              <div className="flex flex-col gap-1">
                <h3 className="font-headline-sm text-headline-sm text-[#1A2B15] dark:text-white font-bold">
                  {t('dashboard.logoutModalTitle')}
                </h3>
                <p className="font-body-md text-body-md text-[#556650] dark:text-gray-300 leading-relaxed">
                  {t('dashboard.logoutModalDesc')}
                </p>
              </div>

              <div className="flex items-center justify-end gap-2.5 pt-2 border-t border-[#DCE5D8]/70 dark:border-emerald-900/30">
                <button
                  type="button"
                  onClick={() => setIsLogoutModalOpen(false)}
                  className="px-4 py-2.5 rounded-xl bg-[#F4F7F2] hover:bg-[#DCE5D8] dark:bg-[#162820] dark:hover:bg-[#1f372c] text-[#1A2B15] dark:text-white text-sm font-semibold transition-colors cursor-pointer"
                >
                  {t('dashboard.cancel')}
                </button>
                <button
                  type="button"
                  onClick={handleConfirmLogout}
                  className="px-4 py-2.5 rounded-xl bg-error text-on-error text-sm font-bold hover:opacity-90 shadow-sm transition-opacity cursor-pointer"
                >
                  {t('dashboard.confirmLogout')}
                </button>
              </div>
            </motion.div>
          </div>
        )}
      </AnimatePresence>
    </div>
  );
}
