import { useState, useEffect, useRef } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import {
  ShoppingBag,
  X,
  Trash2,
  ShieldCheck,
  Lock,
  ArrowRight,
  User,
  Phone,
  MapPin,
  AlertCircle,
  Loader2,
  FileText,
  CheckCircle2,
} from 'lucide-react';
import { useCart } from '../../context/CartContext';
import { useAuth } from '../../context/AuthContext';
import { useSettings } from '../../context/SettingsContext';
import { mockProducts, mockOrders } from '../../data/mockData';
import { openWhatsApp } from '../../services/whatsapp';
import {
  USE_MOCK_API,
  ordersApi,
  formatApiOrder,
  formatQuantity,
} from '../../services/api';
import WhatsAppIcon from '../icons/WhatsAppIcon';

// مكوّن السلة الجانبية المنبثقة مع المزامنة الحية مع سلة Laravel وتأكيد طلبات الحجز
export default function CartDrawer({ onBrowseProducts }) {
  const {
    cartItems,
    isCartOpen,
    closeCart,
    updateQuantity,
    removeFromCart,
    clearCart,
    refreshCart,
    isCartSyncing,
    cartError,
    cartCurrency,
    totalPrice,
    totalPriceUsd,
    totalPriceYer,
    totalCount,
  } = useCart();

  const { user, openAuthModal } = useAuth();
  const { t, isEnglish, convertUsdToYer, convertYerToUsd, exchangeRateStatus } = useSettings();

  // بيانات استلام الطلب السريعة
  const [customBuyerName, setCustomBuyerName] = useState('');
  const defaultBuyerName = user?.name || (isEnglish ? 'Website Guest' : 'زائر عبر الموقع');
  const resolvedBuyerName = customBuyerName.trim() || defaultBuyerName;
  const [buyerPhone, setBuyerPhone] = useState(user?.phone || '');
  const [buyerAddress, setBuyerAddress] = useState(user?.address || user?.city || '');
  const [orderNotes, setOrderNotes] = useState('');
  const [lastCreatedReservation, setLastCreatedReservation] = useState(null);

  // قفل متزامن يمنع إرسال طلبات حجز مكررة عند النقر المتكرر السريع
  const checkoutLockRef = useRef(false);

  useEffect(() => {
    if (user?.phone) {
      setBuyerPhone(user.phone);
    }
    if (user?.address || user?.city) {
      setBuyerAddress(user.address || user.city);
    }
  }, [user]);

  const [isSubmitting, setIsSubmitting] = useState(false);
  const [submitError, setSubmitError] = useState('');

  useEffect(() => {
    if (!isCartOpen) {
      setSubmitError('');
    }
  }, [isCartOpen]);

  // إغلاق السلة الجانبية عند الضغط على زر الهروب
  useEffect(() => {
    const handleKeyDown = (e) => {
      if (e.key === 'Escape' && isCartOpen) {
        closeCart();
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isCartOpen, closeCart]);

  // معالجة النقر على زر تصفح المحاصيل مع إغلاق السلة والتمرير لقسم المحاصيل
  const handleBrowseClick = () => {
    closeCart();
    if (onBrowseProducts) {
      onBrowseProducts();
    } else {
      setTimeout(() => {
        const cropsSection = document.getElementById('coffee-products');
        if (cropsSection) {
          cropsSection.scrollIntoView({ behavior: 'smooth' });
        }
      }, 120);
    }
  };

  // دالة تأكيد طلب الحجز بالربط الحقيقي مع سلة Laravel و POST /api/v1/reservation-orders
  const handleCheckoutWhatsApp = async () => {
    if (cartItems.length === 0 || isSubmitting || checkoutLockRef.current) return;

    // 1. فرض تسجيل الدخول قبل تأكيد الحجز
    if (!user) {
      closeCart();
      openAuthModal(t('auth.orderLoginPrompt'));
      return;
    }

    setSubmitError('');
    setLastCreatedReservation(null);

    // 2. الوضع الحي (!USE_MOCK_API): استرجاع أحدث سلة من الخادم ثم إرسال POST /api/v1/reservation-orders
    if (!USE_MOCK_API) {
      const effectivePhone = (buyerPhone || user?.phone || '').replace(/[\s\-]+/g, '').trim();
      if (!user?.phone && !effectivePhone) {
        setSubmitError(
          isEnglish
            ? 'A valid phone number is required to complete your reservation order.'
            : 'يرجى إدخال رقم هاتف صالح لإتمام طلب الحجز.'
        );
        return;
      }

      checkoutLockRef.current = true;
      setIsSubmitting(true);
      try {
        // استرجاع أحدث حالة للسلة من الخادم قبل إرسال الحجز
        const latestServerItems = await refreshCart();
        if (!Array.isArray(latestServerItems) || latestServerItems.length === 0) {
          setSubmitError(
            isEnglish
              ? 'Your server cart is empty. Please add an approved product and try again.'
              : 'سلتك على الخادم فارغة. يرجى إضافة محصول معتمد والمحاولة مجدداً.'
          );
          return;
        }

        // تجهيز وصف الحجز (بحد أقصى 500 حرف وفق CreateReservationOrderRequest)
        const descParts = [];
        if (buyerAddress.trim()) descParts.push(`${isEnglish ? 'Address' : 'العنوان'}: ${buyerAddress.trim()}`);
        if (orderNotes.trim()) descParts.push(`${isEnglish ? 'Notes' : 'ملاحظات'}: ${orderNotes.trim()}`);
        const finalDescription = descParts.length > 0 ? descParts.join(' - ').slice(0, 500) : '';

        const res = await ordersApi.createFromCart({
          description: finalDescription,
          phone: !user?.phone ? effectivePhone : '',
        });

        const formattedOrder = formatApiOrder(res?.data || res);
        setLastCreatedReservation(formattedOrder);

        // إشعار لوحة المشتري بتحديث سجل الطلبات الحية
        window.dispatchEvent(new Event('orders_updated'));

        // Laravel أفرغ السلة داخل المعاملة، لذا نفرغ الحالة المحلية فقط
        await clearCart({ skipServer: true });

        // فتح محادثة واتساب بتفاصيل الحجز الحقيقية من الخادم
        if (formattedOrder) {
          openWhatsApp(formattedOrder, {
            name: resolvedBuyerName,
            phone: effectivePhone || user?.phone || (isEnglish ? 'To be confirmed' : 'يُحدَّد عند التواصل'),
            city: buyerAddress.trim() || user?.address || user?.city || (isEnglish ? 'To be confirmed' : 'يُحدَّد عند التواصل'),
            isEnglish,
          });
        }
      } catch (err) {
        const errorMsg = err?.message || (isEnglish ? 'Failed to create reservation order. Please check stock and try again.' : 'تعذر إتمام طلب الحجز في الخادم. يرجى التحقق من توفر الكمية أو رقم الهاتف والمحاولة مجدداً.');
        setSubmitError(errorMsg);
      } finally {
        checkoutLockRef.current = false;
        setIsSubmitting(false);
      }
      return;
    }

    // 3. وضع المحاكاة التجريبية (USE_MOCK_API === true) فقط
    const newOrderId = `ORD-2026-${Date.now().toString().slice(-4)}`;
    const newOrder = {
      id: newOrderId,
      type: 'order',
      status: 'confirmed',
      total_price: totalPrice,
      created_at: new Date().toISOString().split('T')[0],
      items: cartItems.map((item) => {
        const matched = mockProducts.find((p) => p.id === item.id);
        const baseName = isEnglish
          ? (item.name_en || matched?.name_en || item.name)
          : (item.name || matched?.name);

        const variantText = item.selectedVariant
          ? ` (${isEnglish ? (item.selectedVariant.label_en || item.selectedVariant.label) : item.selectedVariant.label})`
          : '';

        return {
          product_id: item.id,
          name: `${baseName}${variantText}`,
          quantity: item.quantity,
          price: item.price,
          notes: item.notes || null,
          selectedVariant: item.selectedVariant,
        };
      }),
    };

    // حفظ الطلب الجديد في التخزين المحلي ليظهر فوراً في لوحة حساب المشتري
    try {
      const storedOrders = localStorage.getItem('agritech_coffee_orders');
      const orderList = storedOrders ? JSON.parse(storedOrders) : [...mockOrders];
      const updatedList = [newOrder, ...orderList];
      localStorage.setItem('agritech_coffee_orders', JSON.stringify(updatedList));
      window.dispatchEvent(new Event('orders_updated'));
    } catch (error) {
      console.error('فشل في حفظ الطلب في سجل المشتري محلياً:', error);
    }

    // تفريغ السلة بالكامل وإغلاق النافذة
    clearCart();
    closeCart();

    // فتح محادثة واتساب موثقة برقم الطلب واسم المشتري والتفاصيل الرسمية
    openWhatsApp(newOrder, {
      name: resolvedBuyerName,
      phone: user?.phone || user?.emailOrPhone || (isEnglish ? 'To be confirmed' : 'يُحدَّد عند التواصل'),
      city: buyerAddress.trim() || user?.address || user?.city || (isEnglish ? 'To be confirmed' : 'يُحدَّد عند التواصل'),
      isEnglish,
    });
  };

  // تنسيق إجماليات السلة بالعملة الأصلية والمقابل المعتمد من سعر الصرف الحي فقط (بدون 250 ثابت)
  const cartTotalPrimary = cartCurrency === 'YER'
    ? `${Math.round(totalPrice).toLocaleString()} ${t('product.yerUnit')}`
    : `$${Number(totalPriceUsd ?? totalPrice).toFixed(2)}`;

  const cartTotalSecondary = (() => {
    if (cartCurrency === 'USD') {
      if (totalPriceYer !== null) return `(${totalPriceYer.toLocaleString()} ${t('product.yerUnit')})`;
      return exchangeRateStatus === 'loading' ? (isEnglish ? '(Loading rate...)' : '(جاري جلب الصرف...)') : null;
    }
    if (totalPriceUsd !== null) return `($${totalPriceUsd.toFixed(2)})`;
    return exchangeRateStatus === 'loading' ? (isEnglish ? '(Loading rate...)' : '(جاري جلب الصرف...)') : null;
  })();

  return (
    <AnimatePresence>
      {isCartOpen && (
        <div className="fixed inset-0 z-[110] flex">
          {/* الخلفية الضبابية المعتمة */}
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.25 }}
            onClick={closeCart}
            className="fixed inset-0 z-[110] bg-black/45 backdrop-blur-sm"
          />

          {/* لوحة السلة المنزلقة */}
          <motion.aside
            initial={{ x: isEnglish ? '100%' : '-100%' }}
            animate={{ x: 0 }}
            exit={{ x: isEnglish ? '100%' : '-100%' }}
            transition={{ duration: 0.3, ease: 'easeOut' }}
            aria-label={t('cart.title')}
            className="relative rtl:mr-auto ltr:ml-auto h-full w-full sm:w-[480px] max-w-full bg-surface shadow-2xl flex flex-col border-r border-surface-container overflow-hidden z-[111] text-start"
          >
            {/* 1. رأس السلة الجانبية */}
            <div className="p-5 border-b border-surface-container bg-surface-container-low flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="w-11 h-11 rounded-2xl bg-[#E9F2E4] text-emerald-900 border border-[#31691D]/20 dark:bg-[#31691D]/30 dark:text-[#7BC662] dark:border-[#7BC662]/25 flex items-center justify-center shadow-sm">
                  <ShoppingBag className="w-6 h-6" />
                </div>
                <div>
                  <div className="flex items-center gap-2">
                    <h2 className="font-headline-sm text-headline-sm text-on-surface font-bold">
                      {t('cart.title')}
                    </h2>
                    <span className="px-2.5 py-0.5 rounded-full bg-primary text-white dark:bg-[#31691D] dark:text-white border border-transparent font-label-sm text-label-sm font-bold shadow-xs">
                      {totalCount} {totalCount === 1 ? t('cart.cropSingular') : t('cart.cropPlural')}
                    </span>
                  </div>
                  <p className="font-body-sm text-body-sm text-secondary font-medium mt-0.5 flex items-center gap-1">
                    <ShieldCheck className="w-4 h-4 text-primary" />
                    <span>{t('cart.subtitle')}</span>
                  </p>
                </div>
              </div>

              {/* زر إغلاق السلة */}
              <button
                type="button"
                onClick={closeCart}
                aria-label={t('cart.removeItem')}
                className="w-9 h-9 rounded-full bg-surface-container hover:bg-surface-container-high text-on-surface-variant hover:text-on-surface flex items-center justify-center transition-colors cursor-pointer"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {/* 2. محتوى قائمة المنتجات أو الحالة الفارغة أو تأكيد الحجز */}
            <div className="flex-1 overflow-y-auto p-5 space-y-4">
              {lastCreatedReservation && cartItems.length === 0 && (
                <div className="p-4 rounded-2xl bg-[#E9F2E4] dark:bg-emerald-950/50 border border-[#31691D]/25 text-start space-y-2">
                  <div className="flex items-center gap-2 text-[#31691D] dark:text-[#7BC662] font-bold text-sm">
                    <CheckCircle2 className="w-5 h-5 shrink-0" />
                    <span>
                      {isEnglish
                        ? `Reservation ${lastCreatedReservation.id} created`
                        : `تم إنشاء طلب الحجز ${lastCreatedReservation.id} بنجاح`}
                    </span>
                  </div>
                  <p className="text-xs text-[#1A2B15] dark:text-gray-200">
                    {isEnglish
                      ? `Status: ${lastCreatedReservation.status} • Items: ${lastCreatedReservation.items?.length || 0}`
                      : `الحالة: ${lastCreatedReservation.status} • العناصر: ${lastCreatedReservation.items?.length || 0}`}
                  </p>
                  {lastCreatedReservation.total_price_usd !== null && (
                    <p className="text-xs font-bold text-[#31691D] dark:text-[#7BC662]" dir="ltr">
                      ${Number(lastCreatedReservation.total_price_usd).toFixed(2)}
                      {lastCreatedReservation.total_price_yer !== null
                        ? ` (${Math.round(lastCreatedReservation.total_price_yer).toLocaleString()} ${t('product.yerUnit')})`
                        : ''}
                    </p>
                  )}
                </div>
              )}

              {cartError && (
                <div className="p-3 rounded-xl bg-red-50 dark:bg-red-950/40 border border-red-200 dark:border-red-900/50 text-red-800 dark:text-red-200 text-xs font-semibold flex items-start gap-2 text-start">
                  <AlertCircle className="w-4 h-4 text-red-600 dark:text-red-400 shrink-0 mt-0.5" />
                  <span>{cartError}</span>
                </div>
              )}

              {cartItems.length === 0 ? (
                /* حالة السلة الفارغة بتصميم أنيق */
                <div className="h-full flex flex-col items-center justify-center text-center p-6 space-y-4">
                  <div className="w-20 h-20 rounded-3xl bg-surface-container-low flex items-center justify-center text-outline">
                    <ShoppingBag className="w-10 h-10" />
                  </div>
                  <div className="space-y-1">
                    <h3 className="font-headline-sm text-on-surface font-bold">
                      {t('cart.emptyTitle')}
                    </h3>
                    <p className="font-body-sm text-xs text-on-surface-variant max-w-xs leading-relaxed">
                      {t('cart.emptyDesc')}
                    </p>
                  </div>
                  <button
                    type="button"
                    onClick={handleBrowseClick}
                    className="inline-flex items-center gap-2 px-5 py-2.5 rounded-xl bg-primary text-on-primary font-label-md font-bold hover:bg-[#204613] transition-all shadow-sm cursor-pointer"
                  >
                    <span>{t('cart.browseNow')}</span>
                    <ArrowRight className="w-4 h-4 rtl:rotate-180" />
                  </button>
                </div>
              ) : (
                <>
                  {/* قائمة بطاقات المنتجات المضافة */}
                  {cartItems.map((item) => {
                    const matched = USE_MOCK_API ? mockProducts.find((p) => p.id === item.id) : null;
                    const itemKey = item.cartItemId || item.id;
                    const itemName = isEnglish
                      ? (item.name_en || matched?.name_en || item.name)
                      : (item.name || matched?.name);
                    const itemCurrency = item.currency === 'YER' ? 'YER' : 'USD';
                    const lineRaw = item.line_total ?? (Number(item.price || 0) * Number(item.quantity || 0));
                    const linePrimary = itemCurrency === 'YER'
                      ? `${Math.round(lineRaw).toLocaleString()} ${t('product.yerUnit')}`
                      : `$${Number(item.line_total_usd ?? lineRaw).toFixed(2)}`;
                    const lineSecondary = (() => {
                      if (itemCurrency === 'USD') {
                        const yer = item.line_total_yer !== null && item.line_total_yer !== undefined
                          ? Math.round(Number(item.line_total_yer))
                          : convertUsdToYer(lineRaw);
                        return yer !== null ? `(${yer.toLocaleString()} ${t('product.yerUnit')})` : null;
                      }
                      const usd = item.line_total_usd !== null && item.line_total_usd !== undefined
                        ? Number(item.line_total_usd)
                        : convertYerToUsd(lineRaw);
                      return usd !== null ? `($${usd.toFixed(2)})` : null;
                    })();

                    return (
                      <div
                        key={itemKey}
                        className="flex items-start gap-3.5 p-3.5 bg-surface-container-lowest border border-surface-container rounded-2xl shadow-xs hover:border-primary/30 transition-all text-start"
                      >
                        {/* صورة المنتج */}
                        <img
                          src={item.image_url || matched?.image_url || '/images/coffee-1.jpg'}
                          alt={itemName}
                          className="w-20 h-20 rounded-xl object-cover flex-shrink-0 bg-surface-container-low border border-surface-container"
                        />

                        {/* معلومات المحصول والخيارات والكمية والتحكم */}
                        <div className="flex-1 min-w-0">
                          <div className="flex items-start justify-between gap-1">
                            <h4 className="font-headline-sm text-[15px] font-bold text-on-surface leading-tight truncate">
                              {itemName}
                            </h4>
                            {/* زر حذف المنتج من السلة */}
                            <button
                              type="button"
                              disabled={isCartSyncing}
                              onClick={() => removeFromCart(itemKey)}
                              aria-label={t('cart.removeItem')}
                              className="text-on-surface-variant hover:text-error p-1 rounded-lg hover:bg-error-container/60 transition-colors cursor-pointer disabled:opacity-50"
                            >
                              <Trash2 className="w-4 h-4" />
                            </button>
                          </div>

                          {/* تفاصيل الحجم إن وجدت أو الملاحظات أو السطر الفرعي */}
                          <div className="flex flex-wrap items-center gap-1.5 mt-1.5">
                            {item.selectedVariant && (
                              <span className="text-[11px] font-semibold px-2 py-0.5 rounded-md bg-surface-container-high text-on-surface">
                                {isEnglish ? (item.selectedVariant.label_en || item.selectedVariant.label) : item.selectedVariant.label}
                              </span>
                            )}
                            {item.notes && (
                              <span className="text-[11px] text-on-surface-variant truncate max-w-[200px] block">
                                {item.notes}
                              </span>
                            )}
                            {!item.selectedVariant && !item.notes && (
                              <span className="font-body-sm text-[12px] text-secondary font-medium truncate block">
                                {isEnglish
                                  ? (item.subtitle_en || matched?.subtitle_en || item.subtitle || '')
                                  : (item.subtitle || matched?.subtitle || '')}
                              </span>
                            )}
                          </div>

                          {/* عداد الكمية والسعر */}
                          <div className="flex items-center justify-between mt-3 pt-2 border-t border-surface-container">
                            <div className="flex items-center gap-2 bg-surface-container-low rounded-lg p-1">
                              <button
                                type="button"
                                disabled={isCartSyncing}
                                onClick={() => updateQuantity(itemKey, item.quantity - 1)}
                                aria-label="إنقاص الكمية"
                                className="w-6 h-6 rounded flex items-center justify-center bg-surface hover:bg-surface-container text-on-surface text-sm font-bold shadow-xs active:scale-95 transition-all cursor-pointer disabled:opacity-50"
                              >
                                -
                              </button>
                              <span className="font-label-md text-label-md font-bold px-2 text-on-surface min-w-[20px] text-center">
                                {formatQuantity(item.quantity)}
                              </span>
                              <button
                                type="button"
                                disabled={isCartSyncing}
                                onClick={() => updateQuantity(itemKey, item.quantity + 1)}
                                aria-label="زيادة الكمية"
                                className="w-6 h-6 rounded flex items-center justify-center bg-surface hover:bg-surface-container text-on-surface text-sm font-bold shadow-xs active:scale-95 transition-all cursor-pointer disabled:opacity-50"
                              >
                                +
                              </button>
                            </div>

                            <div className="text-end">
                              <div className="font-headline-sm text-[15px] text-primary font-bold" dir="ltr">
                                {linePrimary}
                              </div>
                              {lineSecondary && (
                                <div className="font-body-sm text-[11px] text-on-surface-variant">
                                  {lineSecondary}
                                </div>
                              )}
                            </div>
                          </div>
                        </div>
                      </div>
                    );
                  })}

                  {/* حقول بيانات استلام الطلب السريعة */}
                  <div className="p-4 rounded-2xl bg-surface-container-lowest border border-surface-container space-y-3.5 shadow-xs text-start">
                    <div className="flex items-center justify-between border-b border-surface-container pb-2">
                      <span className="font-headline-sm text-[14px] text-on-surface font-bold flex items-center gap-1.5">
                        <User className="w-4 h-4 text-primary" />
                        <span>{t('cart.deliveryInfoTitle')}</span>
                      </span>
                      <span className="font-label-sm text-[11px] text-secondary font-medium">
                        {t('cart.quickFill')}
                      </span>
                    </div>

                    <div>
                      <label
                        htmlFor="buyer-name"
                        className="block font-label-md text-xs text-on-surface font-semibold mb-1"
                      >
                        {t('cart.buyerNameLabel')}
                      </label>
                      <input
                        id="buyer-name"
                        type="text"
                        value={customBuyerName !== '' ? customBuyerName : (user?.name || '')}
                        onChange={(e) => setCustomBuyerName(e.target.value)}
                        placeholder={user?.name || t('cart.buyerNamePlaceholder')}
                        className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-outline-variant bg-surface focus:outline-none focus:border-primary focus:ring-1 focus:ring-primary transition-all font-body-md"
                      />
                    </div>

                    {!USE_MOCK_API && user && !user.phone && (
                      <div>
                        <label
                          htmlFor="buyer-phone"
                          className="block font-label-md text-xs text-on-surface font-semibold mb-1 flex items-center gap-1"
                        >
                          <Phone className="w-3.5 h-3.5 text-primary" />
                          <span>
                            {isEnglish ? 'Phone Number (Required for Reservation)' : 'رقم الهاتف (مطلوب لإتمام الحجز)'}
                          </span>
                        </label>
                        <input
                          id="buyer-phone"
                          type="tel"
                          dir="ltr"
                          value={buyerPhone}
                          onChange={(e) => setBuyerPhone(e.target.value)}
                          placeholder="+967771234567"
                          className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-outline-variant bg-surface focus:outline-none focus:border-primary focus:ring-1 focus:ring-primary transition-all font-body-md text-start"
                        />
                      </div>
                    )}

                    <div>
                      <label
                        htmlFor="buyer-address"
                        className="block font-label-md text-xs text-on-surface font-semibold mb-1 flex items-center gap-1"
                      >
                        <MapPin className="w-3.5 h-3.5 text-primary" />
                        <span>{t('cart.buyerAddressLabel')}</span>
                      </label>
                      <input
                        id="buyer-address"
                        type="text"
                        value={buyerAddress}
                        onChange={(e) => setBuyerAddress(e.target.value)}
                        placeholder={t('cart.buyerAddressPlaceholder')}
                        className="w-full text-sm px-3.5 py-2.5 rounded-xl border border-outline-variant bg-surface focus:outline-none focus:border-primary focus:ring-1 focus:ring-primary transition-all font-body-md"
                      />
                    </div>

                    <div>
                      <div className="flex items-center justify-between mb-1">
                        <label
                          htmlFor="order-notes"
                          className="block font-label-md text-xs text-on-surface font-semibold flex items-center gap-1"
                        >
                          <FileText className="w-3.5 h-3.5 text-primary" />
                          <span>{isEnglish ? 'Special Notes (Optional)' : 'ملاحظات إضافية على الطلب (اختياري)'}</span>
                        </label>
                        <span className="text-[10px] text-on-surface-variant font-mono">
                          {orderNotes.length}/1000
                        </span>
                      </div>
                      <textarea
                        id="order-notes"
                        rows={2}
                        maxLength={1000}
                        value={orderNotes}
                        onChange={(e) => setOrderNotes(e.target.value.slice(0, 1000))}
                        placeholder={
                          isEnglish
                            ? 'Special instructions or delivery notes...'
                            : 'أي تعليمات خاصة بالتسليم أو الملاحظات...'
                        }
                        className="w-full text-sm px-3.5 py-2 rounded-xl border border-outline-variant bg-surface focus:outline-none focus:border-primary focus:ring-1 focus:ring-primary transition-all font-body-md resize-none"
                      />
                    </div>
                  </div>
                </>
              )}
            </div>

            {/* 3. أسفل السلة: الإجماليات وزر المتابعة عبر واتساب بعد التحقق من تسجيل الدخول */}
            {cartItems.length > 0 && (
              <div className="p-5 border-t border-surface-container bg-surface-container-low/70 dark:bg-[#141715] dark:border-t dark:border-white/10 space-y-3.5 text-start">
                <div className="space-y-1.5 px-1">
                  <div className="flex items-center justify-between text-body-sm text-on-surface-variant dark:text-neutral-300 font-medium">
                    <span>{t('cart.subtotal')}</span>
                    <span className="font-bold text-on-surface dark:text-white" dir="ltr">{cartTotalPrimary}</span>
                  </div>

                  <div className="flex items-center justify-between text-body-sm text-on-surface-variant dark:text-neutral-300 font-medium">
                    <span>{t('cart.delivery')}</span>
                    <span className="text-primary font-bold">{t('cart.freeDelivery')}</span>
                  </div>

                  <div className="flex items-center justify-between pt-2 border-t border-surface-container dark:border-white/10">
                    <span className="font-headline-sm text-headline-sm text-on-surface dark:text-white font-bold">
                      {t('cart.total')}
                    </span>
                    <div className="text-end">
                      <div className="font-headline-lg text-headline-lg text-primary font-bold" dir="ltr">
                        {cartTotalPrimary}
                      </div>
                      {cartTotalSecondary && (
                        <div className="font-body-sm text-body-sm text-secondary font-semibold">
                          {cartTotalSecondary}
                        </div>
                      )}
                    </div>
                  </div>
                </div>

                {/* إشعار خلو المنصة من بوابات الدفع الإلكتروني */}
                <div className="p-3 rounded-xl bg-surface-container-lowest dark:bg-[#191d1a] border border-primary/20 dark:border-white/10 text-on-surface dark:text-neutral-300 text-[12px] leading-relaxed flex items-start gap-2 shadow-xs">
                  <ShieldCheck className="w-4 h-4 text-primary flex-shrink-0 mt-0.5" />
                  <span>
                    {t('cart.noGatewayNotice')}
                  </span>
                </div>

                {/* رسالة الخطأ عند تعذر إتمام الطلب في الوضع الحي */}
                {submitError && (
                  <div className="p-3 rounded-xl bg-red-50 dark:bg-red-950/40 border border-red-200 dark:border-red-900/50 text-red-800 dark:text-red-200 text-xs font-semibold flex items-start gap-2 text-start">
                    <AlertCircle className="w-4 h-4 text-red-600 dark:text-red-400 shrink-0 mt-0.5" />
                    <span>{submitError}</span>
                  </div>
                )}

                {/* زر تأكيد الطلب مع التحقق الصارم من تسجيل الدخول ومنع النقر المكرر */}
                <button
                  type="button"
                  disabled={isSubmitting}
                  onClick={handleCheckoutWhatsApp}
                  className="w-full py-3.5 px-4 rounded-xl bg-primary hover:bg-[#204613] text-white hover:shadow-xl active:scale-[0.98] transform transition-all duration-200 flex items-center justify-center gap-2.5 font-label-lg text-label-lg font-bold shadow-lg cursor-pointer disabled:opacity-60 disabled:cursor-not-allowed"
                >
                  {isSubmitting ? (
                    <Loader2 className="w-5 h-5 animate-spin" />
                  ) : (
                    <WhatsAppIcon className="w-5 h-5 shrink-0" />
                  )}
                  <span>{isSubmitting ? (isEnglish ? 'Submitting order...' : 'جاري تأكيد الطلب...') : t('cart.confirmWhatsApp')}</span>
                </button>

                <div className="text-center font-label-sm text-xs text-on-surface-variant dark:text-neutral-400 flex items-center justify-center gap-1.5">
                  <Lock className="w-3.5 h-3.5 text-primary" />
                  <span>{t('cart.trustBanner')}</span>
                </div>
              </div>
            )}
          </motion.aside>
        </div>
      )}
    </AnimatePresence>
  );
}
