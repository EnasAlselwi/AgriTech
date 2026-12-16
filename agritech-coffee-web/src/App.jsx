import { useState, useEffect, useMemo, useCallback } from 'react';
import {
  BrowserRouter,
  Routes,
  Route,
  Navigate,
  useLocation,
  useNavigate,
} from 'react-router-dom';
import { motion, AnimatePresence } from 'framer-motion';
import { Lock, LogIn } from 'lucide-react';
import GlobalInteractiveBackground from './components/common/GlobalInteractiveBackground';
import FloatingActions from './components/common/FloatingActions';
import Navbar from './components/layout/Navbar';
import Footer from './components/layout/Footer';
import CartDrawer from './components/modals/CartDrawer';
import FlyToCartOverlay from './components/common/FlyToCartOverlay';
import SettingsDrawer from './components/modals/SettingsDrawer';
import AuthModal from './components/modals/AuthModal';
import HomePage from './pages/HomePage';
import StorePage from './pages/StorePage';
import OriginsPage from './pages/OriginsPage';
import ContactPage from './pages/ContactPage';
import FarmersPage from './pages/FarmersPage';
import BuyerDashboard from './pages/BuyerDashboard';
import { AuthProvider, useAuth } from './context/AuthContext';
import { FavoritesProvider } from './context/FavoritesContext';
import { CartProvider } from './context/CartContext';
import { SettingsProvider, useSettings } from './context/SettingsContext';
import { SITE_CONFIG } from './config/siteConfig';
import { mockProducts, CATEGORIES } from './data/mockData';
import { openWhatsApp } from './services/whatsapp';
import {
  USE_MOCK_API,
  productsApi,
  cartApi,
  ordersApi,
  formatApiProduct,
  formatApiOrder,
  normalizeClassificationKey,
} from './services/api';

// مكوّن التمرير التلقائي لأعلى الصفحة عند الانتقال بين المسارات
function ScrollToTop() {
  const { pathname, search } = useLocation();

  useEffect(() => {
    window.scrollTo(0, 0);
  }, [pathname, search]);

  return null;
}

// غلاف صفحة حساب المشتري للتحقق من الجلسة وإتاحة تسجيل الدخول المباشر عند زيارة الرابط
function ProfileRoute({ onReturnToStore }) {
  const { user, requireAuth } = useAuth();
  const { isEnglish, t } = useSettings();

  if (user) {
    return <BuyerDashboard onReturnToStore={onReturnToStore} />;
  }

  return (
    <div className="w-full py-16 px-margin min-h-[65vh] flex items-center justify-center">
      <div className="max-w-md w-full rounded-3xl bg-white dark:bg-[#122019] border border-[#DCE5D8] dark:border-emerald-900/40 p-7 text-center shadow-sm space-y-4">
        <div className="w-14 h-14 rounded-2xl bg-[#E9F2E4] dark:bg-[#162820] text-[#31691D] dark:text-[#7BC662] flex items-center justify-center mx-auto">
          <Lock className="w-6 h-6" />
        </div>
        <h1 className="font-headline-sm text-xl font-bold text-[#1A2B15] dark:text-white">
          {isEnglish ? 'Sign In to View Your Account' : 'سجّل الدخول لعرض حسابك'}
        </h1>
        <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-300 leading-relaxed">
          {isEnglish
            ? 'Please sign in to access your profile details and track your orders and reservations.'
            : 'يرجى تسجيل الدخول لاستعراض بياناتك الأساسية ومتابعة سجل طلباتك وحجوزاتك.'}
        </p>
        <div className="flex flex-col sm:flex-row items-center gap-2.5 pt-2">
          <button
            type="button"
            onClick={() => requireAuth(() => {})}
            className="w-full sm:flex-1 py-2.5 px-4 rounded-xl bg-[#31691D] hover:bg-[#255215] text-white text-sm font-bold flex items-center justify-center gap-2 transition-colors cursor-pointer"
          >
            <LogIn className="w-4 h-4" />
            <span>{t('navbar.login')}</span>
          </button>
          <button
            type="button"
            onClick={onReturnToStore}
            className="w-full sm:w-auto py-2.5 px-4 rounded-xl bg-[#F4F7F2] hover:bg-[#DCE5D8] dark:bg-[#162820] dark:hover:bg-[#1f372c] text-[#1A2B15] dark:text-white text-sm font-semibold transition-colors cursor-pointer"
          >
            {t('dashboard.returnToStore')}
          </button>
        </div>
      </div>
    </div>
  );
}

// المكوّن الداخلي للتطبيق مع المسارات المستقلة لكل صفحة
function AppContent() {
  const { openSettings, isEnglish } = useSettings();
  const { user } = useAuth();
  const location = useLocation();
  const navigate = useNavigate();

  // مزامنة عنوان المتصفح مع اسم المنصة والشعار الفرعي حسب اللغة النشطة
  useEffect(() => {
    const lang = isEnglish ? 'en' : 'ar';
    document.title = `${SITE_CONFIG.brand.name} | ${SITE_CONFIG.brand.subtitle[lang]}`;
  }, [isEnglish]);

  // قائمة المنتجات المعتمدة وحالات التحميل والخطأ (في الوضع الحي تبدأ فارغة ولا تُعرض أي بيانات وهمية)
  const [products, setProducts] = useState(USE_MOCK_API ? mockProducts : []);
  const [productsLoading, setProductsLoading] = useState(!USE_MOCK_API);
  const [productsError, setProductsError] = useState('');

  const loadLiveProducts = useCallback(async () => {
    if (USE_MOCK_API) return;
    setProductsLoading(true);
    setProductsError('');
    try {
      const res = await productsApi.list({ per_page: 50 });
      const apiList = Array.isArray(res?.data) ? res.data : [];
      const formatted = apiList.map(formatApiProduct).filter(Boolean);
      setProducts(formatted);
    } catch (err) {
      console.warn('تعذر جلب المنتجات من خادم Laravel:', err?.message);
      setProducts([]);
      setProductsError(
        err?.message ||
          (isEnglish
            ? 'Failed to load approved products from the server.'
            : 'تعذر تحميل المحاصيل المعتمدة من الخادم.')
      );
    } finally {
      setProductsLoading(false);
    }
  }, [isEnglish]);

  useEffect(() => {
    if (USE_MOCK_API) return;
    loadLiveProducts();
  }, [loadLiveProducts]);

  // اشتقاق فلاتر التصنيف في الوضع الحي فقط من القيم الفعلية القادمة من الخادم (processing_method)
  // دون اختراع فئات غير موجودة على جدول products في Laravel
  const categories = useMemo(() => {
    if (USE_MOCK_API) {
      return CATEGORIES;
    }
    const base = [{ id: 'all', name: 'الكل', name_en: 'All' }];
    const seen = new Set(['all']);
    for (const product of products) {
      const rawMethod = product.processing_method ? String(product.processing_method).trim() : '';
      const key = normalizeClassificationKey(rawMethod);
      if (key && !seen.has(key)) {
        seen.add(key);
        base.push({
          id: key,
          name: rawMethod,
          name_en: rawMethod,
        });
      }
    }
    return base;
  }, [products]);

  // دالة الانتقال المباشر إلى صفحة المتجر من السلة أو حساب المشتري
  const handleBrowseProducts = () => {
    navigate('/store');
  };

  // دالة الطلب المباشر عبر واتساب لمحصول فردي
  const handleWhatsAppOrder = async (product) => {
    const orderNotes = product.notes ? String(product.notes).slice(0, 1000) : null;
    const singleOrder = {
      id: `ORD-${Date.now().toString().slice(-4)}`,
      type: product.is_reservable ? 'reservation' : 'order',
      status: 'pending',
      total_price: (Number(product.price) || 0) * (product.quantity || 1),
      created_at: new Date().toISOString().split('T')[0],
      notes: orderNotes,
      items: [
        {
          product_id: product.id,
          name: product.name,
          quantity: product.quantity || 1,
          price: product.price,
        },
      ],
    };

    // مزامنة الحجز المباشر مع خادم Laravel وفق مسار السلة المعتمد: POST /cart/items ثم POST /reservation-orders
    if (!USE_MOCK_API) {
      try {
        await cartApi.addItem({
          product_id: Number(product.product_id || product.id),
          quantity: Number(product.quantity) || 1,
        });

        const res = await ordersApi.createFromCart({
          description: orderNotes || '',
          phone: user?.phone || '',
        });

        const formatted = formatApiOrder(res?.data || res);
        window.dispatchEvent(new CustomEvent('orders_updated'));

        const customerInfo = {
          name: user?.name || (isEnglish ? 'Website Guest' : 'زائر عبر الموقع'),
          phone: user?.phone || user?.emailOrPhone || (isEnglish ? 'To be confirmed' : 'يُحدَّد عند التواصل'),
          city: user?.address || user?.city || (isEnglish ? 'To be confirmed' : 'يُحدَّد عند التواصل'),
          isEnglish,
        };

        openWhatsApp(formatted || singleOrder, customerInfo);
        return;
      } catch (err) {
        console.error('تعذر حفظ طلب الحجز في خادم Laravel:', err);
        alert(
          err?.message ||
            (isEnglish
              ? 'Failed to submit reservation. Please check quantity, phone number, and try again.'
              : 'تعذر إتمام طلب الحجز، يرجى التحقق من توفر الكمية ورقم الهاتف والمحاولة مرة أخرى.')
        );
        return;
      }
    }

    const customerInfo = {
      name: user?.name || (isEnglish ? 'Website Guest' : 'زائر عبر الموقع'),
      phone: user?.phone || user?.emailOrPhone || (isEnglish ? 'To be confirmed' : 'يُحدَّد عند التواصل'),
      city: user?.address || user?.city || (isEnglish ? 'To be confirmed' : 'يُحدَّد عند التواصل'),
      isEnglish,
    };

    openWhatsApp(singleOrder, customerInfo);
  };

  return (
    <div className="min-h-screen bg-[#F4F7F2] dark:bg-[#111411] text-[#1A2B15] dark:text-[#e2e5e0] flex flex-col font-sans transition-colors duration-200 relative overflow-x-hidden">
      {/* التمرير التلقائي لأعلى الصفحة عند كل تنقل */}
      <ScrollToTop />

      {/* 0. الخلفية التفاعلية الشاملة لكامل المنصة */}
      <GlobalInteractiveBackground />

      {/* 1. الشريط العلوي الثابت بمسارات الصفحات المستقلة */}
      <Navbar />

      {/* 2. نافذة السلة الجانبية المنزلقة */}
      <CartDrawer onBrowseProducts={handleBrowseProducts} />

      {/* طبقة تأثير طيران المنتج نحو السلة */}
      <FlyToCartOverlay />

      {/* 3. لوحة إعدادات المنصة والمظهر الجانبية */}
      <SettingsDrawer />

      {/* 4. نافذة تسجيل الدخول وإنشاء الحساب المنبثقة */}
      <AuthModal />

      {/* 5. محتوى الصفحة النشطة وفق المسار المحدد */}
      <main className="flex-1 pt-24 sm:pt-28 relative z-10">
        <AnimatePresence mode="wait">
          <motion.div
            key={location.pathname}
            initial={{ opacity: 0, y: 10 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -10 }}
            transition={{ duration: 0.25, ease: 'easeOut' }}
          >
            <Routes location={location}>
              <Route
                path="/"
                element={
                  <HomePage
                    products={products}
                    productsLoading={productsLoading}
                    productsError={productsError}
                    onRetryProducts={loadLiveProducts}
                    onWhatsAppOrder={handleWhatsAppOrder}
                  />
                }
              />
              <Route
                path="/store"
                element={
                  <StorePage
                    products={products}
                    categories={categories}
                    productsLoading={productsLoading}
                    productsError={productsError}
                    onRetryProducts={loadLiveProducts}
                    onWhatsAppOrder={handleWhatsAppOrder}
                  />
                }
              />
              <Route path="/origins" element={<OriginsPage />} />
              <Route path="/contact" element={<ContactPage />} />
              <Route path="/farmers" element={<FarmersPage />} />
              <Route
                path="/profile"
                element={<ProfileRoute onReturnToStore={handleBrowseProducts} />}
              />
              <Route path="*" element={<Navigate to="/" replace />} />
            </Routes>
          </motion.div>
        </AnimatePresence>
      </main>

      {/* 6. التذييل السفلي للمنصة */}
      <div className="relative z-10">
        <Footer onOpenSettings={openSettings} />
      </div>

      {/* 7. الأزرار العائمة الذكية */}
      <FloatingActions />
    </div>
  );
}

// المكوّن الجذري للتطبيق مغلّف بموجّه المسارات ومزودي السياق
export default function App() {
  return (
    <BrowserRouter>
      <SettingsProvider>
        <AuthProvider>
          <FavoritesProvider>
            <CartProvider>
              <AppContent />
            </CartProvider>
          </FavoritesProvider>
        </AuthProvider>
      </SettingsProvider>
    </BrowserRouter>
  );
}
