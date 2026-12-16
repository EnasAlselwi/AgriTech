import { createContext, useContext, useState, useEffect, useMemo, useCallback } from 'react';
import { useAuth } from './AuthContext';
import { useSettings } from './SettingsContext';
import {
  USE_MOCK_API,
  cartApi,
  formatApiCartItem,
} from '../services/api';

const CartContext = createContext(null);
const CART_STORAGE_KEY = 'agritech_coffee_cart';

export function CartProvider({ children }) {
  const { user } = useAuth();
  const { exchangeRate } = useSettings();

  const isLiveBuyer = !USE_MOCK_API && Boolean(user) && user?.role === 'buyer';

  const [cartItems, setCartItems] = useState(() => {
    // في وضع المحاكاة أو للزائر غير المسجل: استرجاع السلة المحلية
    try {
      const saved = localStorage.getItem(CART_STORAGE_KEY);
      return saved ? JSON.parse(saved) : [];
    } catch {
      return [];
    }
  });

  const [isCartOpen, setIsCartOpen] = useState(false);
  const [flyingItems, setFlyingItems] = useState([]);
  const [isCartSyncing, setIsCartSyncing] = useState(false);
  const [cartError, setCartError] = useState('');

  // حفظ السلة محلياً فقط في وضع المحاكاة أو قبل تسجيل الدخول
  useEffect(() => {
    if (isLiveBuyer) return;
    try {
      localStorage.setItem(CART_STORAGE_KEY, JSON.stringify(cartItems));
    } catch (error) {
      console.error('فشل في حفظ السلة محلياً:', error);
    }
  }, [cartItems, isLiveBuyer]);

  // استرجاع أحدث سلة من خادم Laravel (GET /api/v1/cart)
  const refreshCart = useCallback(async () => {
    if (!isLiveBuyer) return cartItems;

    setIsCartSyncing(true);
    setCartError('');
    try {
      const res = await cartApi.get();
      const rawItems = Array.isArray(res?.data?.items) ? res.data.items : [];
      const mapped = rawItems.map(formatApiCartItem).filter(Boolean);
      setCartItems(mapped);
      return mapped;
    } catch (err) {
      const msg = err?.message || 'تعذر مزامنة السلة مع الخادم.';
      setCartError(msg);
      return null;
    } finally {
      setIsCartSyncing(false);
    }
  }, [isLiveBuyer]);

  // تحميل السلة من Laravel تلقائياً عند تسجيل دخول المشتري أو تحديث الصفحة (مع دمج أي عناصر أضافها قبل الدخول)
  useEffect(() => {
    if (!isLiveBuyer) {
      if (!USE_MOCK_API && !user) {
        // عند تسجيل الخروج في الوضع الحي نعيد تفريغ سلة المشتري السابقة من الذاكرة
        setCartItems([]);
      }
      return;
    }

    let isMounted = true;
    const syncInitialCart = async () => {
      setIsCartSyncing(true);
      setCartError('');
      try {
        // إذا كان الزائر قد أضاف منتجات قبل تسجيل الدخول، يتم إرسالها إلى سلة Laravel ثم مسح التخزين المحلي
        let localDraft = [];
        try {
          const saved = localStorage.getItem(CART_STORAGE_KEY);
          if (saved) {
            const parsed = JSON.parse(saved);
            if (Array.isArray(parsed)) localDraft = parsed;
          }
        } catch {
          localDraft = [];
        }

        if (localDraft.length > 0) {
          for (const draft of localDraft) {
            const pid = Number(draft.product_id || draft.id);
            const qty = Number(draft.quantity) || 1;
            if (pid > 0 && qty > 0) {
              try {
                await cartApi.addItem({ product_id: pid, quantity: qty });
              } catch {
                // تجاهل العناصر غير الصالحة أو غير المعتمدة واستمر بتحميل سلة الخادم
              }
            }
          }
          try {
            localStorage.removeItem(CART_STORAGE_KEY);
          } catch {
            // تجاهل
          }
        }

        const res = await cartApi.get();
        if (!isMounted) return;
        const rawItems = Array.isArray(res?.data?.items) ? res.data.items : [];
        setCartItems(rawItems.map(formatApiCartItem).filter(Boolean));
      } catch (err) {
        if (isMounted) {
          setCartError(err?.message || 'تعذر استرجاع السلة من الخادم.');
        }
      } finally {
        if (isMounted) setIsCartSyncing(false);
      }
    };

    syncInitialCart();
    return () => {
      isMounted = false;
    };
  }, [isLiveBuyer, user]);

  // إضافة منتج إلى السلة (في الوضع الحي: POST /api/v1/cart/items ثم تحديث السلة من الخادم)
  const addToCart = async (product, quantity = 1, options = {}) => {
    const qty = typeof quantity === 'number' && quantity > 0 ? quantity : 1;
    setCartError('');

    if (isLiveBuyer) {
      setIsCartSyncing(true);
      try {
        const productId = Number(product.product_id || product.id);
        await cartApi.addItem({ product_id: productId, quantity: qty });
        const latest = await refreshCart();
        if (options.openDrawer !== false) {
          setIsCartOpen(true);
        }
        return { success: true, items: latest };
      } catch (err) {
        const msg = err?.message || 'تعذر إضافة المحصول إلى السلة.';
        setCartError(msg);
        if (options.openDrawer !== false) {
          setIsCartOpen(true);
        }
        return { success: false, error: msg };
      } finally {
        setIsCartSyncing(false);
      }
    }

    // وضع المحاكاة أو الزائر قبل تسجيل الدخول
    const variant = options.selectedVariant || (product.variants && product.variants[0]) || null;
    const unitPrice = options.unitPrice ?? (variant ? Number(variant.price) : Number(product.price));
    const notes = options.notes ? String(options.notes).trim().slice(0, 500) : '';
    const cartItemId = options.cartItemId || `${product.id}-${variant?.id || 'def'}`;

    setCartItems((prevItems) => {
      const existingIndex = prevItems.findIndex(
        (item) => (item.cartItemId || item.id) === cartItemId
      );

      if (existingIndex > -1) {
        const updated = [...prevItems];
        updated[existingIndex] = {
          ...updated[existingIndex],
          quantity: updated[existingIndex].quantity + qty,
          notes: notes || updated[existingIndex].notes || '',
        };
        return updated;
      }

      return [
        ...prevItems,
        {
          ...product,
          cartItemId,
          price: unitPrice,
          currency: product.currency || 'USD',
          originalPrice: variant ? Number(variant.price) : Number(product.price),
          selectedVariant: variant,
          notes,
          name: product.name,
          name_en: product.name_en || product.name,
          subtitle: product.subtitle || '',
          subtitle_en: product.subtitle_en || '',
          quantity: qty,
        },
      ];
    });

    if (options.openDrawer !== false) {
      setIsCartOpen(true);
    }
    return { success: true };
  };

  const triggerFlyToCart = (item) => {
    setFlyingItems((prev) => [...prev, item]);
  };

  const removeFlyingItem = (id) => {
    setFlyingItems((prev) => prev.filter((item) => item.id !== id));
  };

  // حذف منتج من السلة (في الوضع الحي: DELETE /api/v1/cart/items/{cartItem})
  const removeFromCart = async (cartItemKey) => {
    setCartError('');
    if (isLiveBuyer) {
      const target = cartItems.find(
        (item) => (item.cartItemId || item.id) === cartItemKey || item.cart_item_id === cartItemKey
      );
      if (target?.cart_item_id) {
        setIsCartSyncing(true);
        try {
          await cartApi.removeItem(target.cart_item_id);
          await refreshCart();
          return;
        } catch (err) {
          setCartError(err?.message || 'تعذر حذف العنصر من السلة.');
          return;
        } finally {
          setIsCartSyncing(false);
        }
      }
    }

    setCartItems((prevItems) =>
      prevItems.filter((item) => (item.cartItemId || item.id) !== cartItemKey)
    );
  };

  // تحديث كمية عنصر في السلة (في الوضع الحي: PATCH /api/v1/cart/items/{cartItem})
  const updateQuantity = async (cartItemKey, newQuantity) => {
    if (newQuantity <= 0) {
      await removeFromCart(cartItemKey);
      return;
    }

    setCartError('');
    if (isLiveBuyer) {
      const target = cartItems.find(
        (item) => (item.cartItemId || item.id) === cartItemKey || item.cart_item_id === cartItemKey
      );
      if (target?.cart_item_id) {
        setIsCartSyncing(true);
        try {
          await cartApi.updateItem(target.cart_item_id, newQuantity);
          await refreshCart();
          return;
        } catch (err) {
          setCartError(err?.message || 'تعذر تحديث الكمية في السلة.');
          return;
        } finally {
          setIsCartSyncing(false);
        }
      }
    }

    setCartItems((prevItems) =>
      prevItems.map((item) =>
        (item.cartItemId || item.id) === cartItemKey
          ? { ...item, quantity: newQuantity }
          : item
      )
    );
  };

  // تفريغ السلة بالكامل (في الوضع الحي: DELETE /api/v1/cart/items)
  const clearCart = async ({ skipServer = false } = {}) => {
    setCartError('');
    if (isLiveBuyer && !skipServer) {
      setIsCartSyncing(true);
      try {
        await cartApi.clear();
      } catch (err) {
        setCartError(err?.message || 'تعذر تفريغ السلة في الخادم.');
      } finally {
        setIsCartSyncing(false);
      }
    }
    setCartItems([]);
  };

  const openCart = () => setIsCartOpen(true);
  const closeCart = () => setIsCartOpen(false);
  const clearCartError = () => setCartError('');

  // احتساب الإجماليات بالعملة الأصلية + USD + YER باستخدام قيم الخادم أو سعر الصرف الحي فقط
  const cartCurrency = useMemo(() => {
    const first = cartItems[0];
    return first?.currency || 'USD';
  }, [cartItems]);

  const totalPrice = useMemo(() => {
    return cartItems.reduce((sum, item) => {
      if (item.line_total !== undefined && item.line_total !== null) {
        return sum + Number(item.line_total);
      }
      return sum + Number(item.price || 0) * Number(item.quantity || 0);
    }, 0);
  }, [cartItems]);

  const totalPriceUsd = useMemo(() => {
    let allKnown = cartItems.length > 0;
    const sum = cartItems.reduce((acc, item) => {
      if (item.line_total_usd !== undefined && item.line_total_usd !== null) {
        return acc + Number(item.line_total_usd);
      }
      if ((item.currency || 'USD') === 'USD') {
        return acc + Number(item.price || 0) * Number(item.quantity || 0);
      }
      if (exchangeRate && exchangeRate > 0) {
        return acc + (Number(item.price || 0) * Number(item.quantity || 0)) / exchangeRate;
      }
      allKnown = false;
      return acc;
    }, 0);
    return allKnown ? Number(sum.toFixed(2)) : null;
  }, [cartItems, exchangeRate]);

  const totalPriceYer = useMemo(() => {
    let allKnown = cartItems.length > 0;
    const sum = cartItems.reduce((acc, item) => {
      if (item.line_total_yer !== undefined && item.line_total_yer !== null) {
        return acc + Number(item.line_total_yer);
      }
      if ((item.currency || 'USD') === 'YER') {
        return acc + Number(item.price || 0) * Number(item.quantity || 0);
      }
      if (exchangeRate && exchangeRate > 0) {
        return acc + Number(item.price || 0) * Number(item.quantity || 0) * exchangeRate;
      }
      allKnown = false;
      return acc;
    }, 0);
    return allKnown ? Math.round(sum) : null;
  }, [cartItems, exchangeRate]);

  const totalCount = useMemo(() => {
    return cartItems.reduce((sum, item) => sum + Number(item.quantity || 0), 0);
  }, [cartItems]);

  const value = {
    cartItems,
    isCartOpen,
    setIsCartOpen,
    openCart,
    closeCart,
    addToCart,
    removeFromCart,
    updateQuantity,
    clearCart,
    refreshCart,
    isCartSyncing,
    cartError,
    clearCartError,
    cartCurrency,
    totalPrice,
    totalPriceUsd,
    totalPriceYer,
    totalCount,
    flyingItems,
    triggerFlyToCart,
    removeFlyingItem,
  };

  return <CartContext.Provider value={value}>{children}</CartContext.Provider>;
}

export function useCart() {
  const context = useContext(CartContext);
  if (!context) {
    throw new Error('useCart must be used within a CartProvider');
  }
  return context;
}

export default CartContext;
