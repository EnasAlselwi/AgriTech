import { createContext, useContext, useState, useEffect } from 'react';
import {
  isFirebaseConfigured,
  auth,
  googleProvider,
  facebookProvider,
  signInWithPopup,
  signOut as firebaseSignOut,
} from '../config/firebase';
import {
  USE_MOCK_API,
  authApi,
  tokenStorage,
} from '../services/api';
import { SITE_CONFIG } from '../config/siteConfig';

const AuthContext = createContext(null);
const AUTH_STORAGE_KEY = 'agritech_coffee_user';

const sanitizePhone = (val) => {
  return String(val || '').replace(/[\s\-_]/g, '').trim();
};

const checkIsAdminMock = (val) => {
  if (!USE_MOCK_API) return false;
  const raw = String(val || '').trim().toLowerCase();
  const cleanPhone = sanitizePhone(raw);
  return (
    cleanPhone === '770000000' ||
    cleanPhone.endsWith('770000000') ||
    cleanPhone === '777000000' ||
    cleanPhone.endsWith('777000000') ||
    raw === 'admin@agrimarket.com'
  );
};

const mapApiUser = (apiUser = {}, fallback = {}) => {
  const fullName =
    [apiUser.first_name, apiUser.last_name].filter(Boolean).join(' ') ||
    apiUser.buyer?.buyer_name ||
    apiUser.farmer?.full_name ||
    apiUser.name ||
    fallback.name ||
    `عميل ${SITE_CONFIG.brand.name}`;

  return {
    ...apiUser,
    id: apiUser.user_id || apiUser.id || fallback.id,
    name: fullName,
    first_name: apiUser.first_name || fallback.first_name || '',
    last_name: apiUser.last_name || fallback.last_name || '',
    email: apiUser.email || fallback.email || '',
    phone: apiUser.phone || fallback.phone || '',
    emailOrPhone: apiUser.email || apiUser.phone || fallback.emailOrPhone || '',
    role: apiUser.role || 'buyer',
    provider: fallback.provider || apiUser.auth_provider || 'local',
    avatar: fallback.avatar || '',
    photoURL: fallback.photoURL || '',
  };
};

export function AuthProvider({ children }) {
  const [user, setUser] = useState(() => {
    try {
      const saved = localStorage.getItem(AUTH_STORAGE_KEY);
      if (saved) {
        const parsed = JSON.parse(saved);
        if (USE_MOCK_API) {
          const isMockAdmin =
            checkIsAdminMock(parsed.phone) ||
            checkIsAdminMock(parsed.emailOrPhone) ||
            checkIsAdminMock(parsed.email);
          if (isMockAdmin) {
            parsed.role = 'admin';
            parsed.badge = 'مالك المنصة';
          }
        } else if (!parsed.role) {
          parsed.role = 'buyer';
        }
        return parsed;
      }
      return null;
    } catch {
      return null;
    }
  });

  const [isAuthModalOpen, setIsAuthModalOpen] = useState(false);
  const [authPromptMessage, setAuthPromptMessage] = useState('');

  useEffect(() => {
    try {
      if (user) {
        localStorage.setItem(AUTH_STORAGE_KEY, JSON.stringify(user));
      } else {
        localStorage.removeItem(AUTH_STORAGE_KEY);
      }
    } catch (error) {
      console.error('فشل في حفظ بيانات الجلسة محلياً:', error);
    }
  }, [user]);

  // استرجاع المستخدم الموثق تلقائياً من خادم Laravel عبر توكن Sanctum عند بدء التطبيق
  useEffect(() => {
    if (USE_MOCK_API) return;

    const token = tokenStorage.getToken();
    if (!token) return;

    let isMounted = true;
    authApi
      .getCurrentUser()
      .then((res) => {
        if (!isMounted) return;
        const apiUser = res?.data || res?.user || res;
        if (apiUser && (apiUser.user_id || apiUser.email)) {
          setUser(mapApiUser(apiUser));
        }
      })
      .catch((err) => {
        console.warn('تعذر استرجاع جلسة المستخدم من الخادم:', err?.message);
      });

    return () => {
      isMounted = false;
    };
  }, []);

  useEffect(() => {
    if (typeof window === 'undefined') return;

    const handleUnauthorized = () => {
      setUser(null);
      setAuthPromptMessage('');
    };

    window.addEventListener('agritech:unauthorized', handleUnauthorized);
    return () => {
      window.removeEventListener('agritech:unauthorized', handleUnauthorized);
    };
  }, []);

  // تسجيل الدخول بالبريد الإلكتروني وكلمة المرور (POST /api/v1/auth/login)
  const login = async (credentials = {}) => {
    const normalizedEmail = String(credentials.email || credentials.identifier || '').trim().toLowerCase();
    const cleanPhone = sanitizePhone(credentials.phone || '');

    if (!USE_MOCK_API) {
      try {
        const res = await authApi.login({
          email: normalizedEmail,
          password: credentials.password,
        });

        const token = res?.data?.token || res?.token || res?.access_token;
        if (token) {
          tokenStorage.setToken(token);
        }

        const apiUser = res?.data?.user || res?.user || res?.data || {};
        const loggedUser = mapApiUser(apiUser, { email: normalizedEmail, provider: 'local' });

        setUser(loggedUser);
        setAuthPromptMessage('');
        setIsAuthModalOpen(false);
        return { success: true, user: loggedUser };
      } catch (err) {
        const errorMsg = err?.message || 'فشل تسجيل الدخول. يرجى التحقق من صحة البيانات.';
        return { success: false, error: errorMsg, errors: err?.errors };
      }
    }

    const hasExplicitName = Boolean(credentials.name && credentials.name.trim());
    const isAdminUser = USE_MOCK_API && (checkIsAdminMock(normalizedEmail) || checkIsAdminMock(cleanPhone));
    const userRole = isAdminUser ? 'admin' : 'buyer';
    const displayName = hasExplicitName
      ? credentials.name.trim()
      : (isAdminUser ? 'مالك المنصة' : `عميل ${SITE_CONFIG.brand.name}`);

    const nameParts = displayName.trim().split(/\s+/);
    const loggedUser = {
      id: userRole === 'admin' ? 'USR-ADMIN-01' : 'USR-2026-101',
      name: displayName,
      first_name: nameParts[0] || '',
      last_name: nameParts.slice(1).join(' ') || '',
      phone: cleanPhone || (userRole === 'admin' ? '770000000' : '771234567'),
      emailOrPhone: normalizedEmail || cleanPhone || 'buyer@agrimarket.com',
      email: normalizedEmail.includes('@') ? normalizedEmail : (userRole === 'admin' ? 'admin@agrimarket.com' : 'buyer@agrimarket.com'),
      role: userRole,
      badge: userRole === 'admin' ? 'مالك المنصة' : '',
      isFarmerPartner: false,
      provider: 'local',
    };

    setUser(loggedUser);
    setAuthPromptMessage('');
    setIsAuthModalOpen(false);
    return { success: true, user: loggedUser };
  };

  // إنشاء حساب مشتري جديد (POST /api/v1/auth/register)
  const register = async (userData = {}) => {
    const firstName = String(userData.first_name || '').trim();
    const lastName = String(userData.last_name || '').trim();
    const username = String(userData.username || '').replace(/\s+/g, '').trim();
    const email = String(userData.email || '').trim().toLowerCase();
    const cleanPhone = sanitizePhone(userData.phone || '');

    if (!USE_MOCK_API) {
      try {
        const res = await authApi.register({
          first_name: firstName,
          last_name: lastName,
          username,
          email,
          phone: cleanPhone,
          password: userData.password,
        });

        const token = res?.data?.token || res?.token || res?.access_token;
        if (token) {
          tokenStorage.setToken(token);
        }

        const apiUser = res?.data?.user || res?.user || res?.data || {};
        const registeredUser = mapApiUser(apiUser, {
          first_name: firstName,
          last_name: lastName,
          email,
          phone: cleanPhone,
          provider: 'local',
        });

        setUser(registeredUser);
        setAuthPromptMessage('');
        setIsAuthModalOpen(false);
        return { success: true, user: registeredUser };
      } catch (err) {
        const errorMsg = err?.message || 'فشل إنشاء الحساب. يرجى التحقق من صحة البيانات.';
        return { success: false, error: errorMsg, errors: err?.errors };
      }
    }

    const fullName = [firstName, lastName].filter(Boolean).join(' ') || `عميل ${SITE_CONFIG.brand.name}`;
    const isAdminUser = USE_MOCK_API && (checkIsAdminMock(cleanPhone) || checkIsAdminMock(email));
    const assignedRole = isAdminUser ? 'admin' : 'buyer';

    const newUser = {
      id: assignedRole === 'admin' ? 'USR-ADMIN-01' : `USR-${Date.now().toString().slice(-4)}`,
      first_name: firstName,
      last_name: lastName,
      name: fullName,
      username: username || `user_${Date.now().toString().slice(-4)}`,
      email: email || 'buyer@agrimarket.com',
      phone: cleanPhone,
      emailOrPhone: email || cleanPhone,
      role: assignedRole,
      badge: assignedRole === 'admin' ? 'مالك المنصة' : '',
      isFarmerPartner: false,
      provider: 'local',
    };

    setUser(newUser);
    setAuthPromptMessage('');
    setIsAuthModalOpen(false);
    return { success: true, user: newUser };
  };

  // دالة مشتركة لتسجيل الدخول الاجتماعي (Google أو Facebook) عبر Firebase ثم التحقق في Laravel
  const loginWithSocialProvider = async (providerName, providerInstance, isEnglish = false) => {
    const label = providerName === 'facebook' ? 'Facebook' : 'Google';
    if (!isFirebaseConfigured || !auth || !providerInstance) {
      const errorMsg = isEnglish
        ? `Firebase (${label}) is not configured in .env. Please configure your project keys.`
        : `إعدادات Firebase (${label}) غير مكتملة في ملف .env. يرجى إضافة مفاتيح المشروع.`;
      return { success: false, error: errorMsg };
    }

    try {
      const result = await signInWithPopup(auth, providerInstance);
      const fbUser = result?.user;

      if (!fbUser) {
        throw new Error(isEnglish ? `No user data received from ${label}.` : `لم يتم استرجاع بيانات المستخدم من ${label}.`);
      }

      // في الوضع الحقيقي: إرسال Firebase ID Token إلى Laravel POST /api/v1/auth/social
      // وتخزين Laravel Sanctum Token فقط (لا يُخزَّن Firebase ID Token أبداً)
      if (!USE_MOCK_API) {
        const firebaseIdToken = await fbUser.getIdToken(true);
        try {
          const res = await authApi.socialLogin({
            provider: providerName,
            id_token: firebaseIdToken,
          });
          const sanctumToken = res?.data?.token || res?.token;
          if (!sanctumToken) {
            throw new Error(isEnglish ? 'Backend did not return a session token.' : 'لم يُعد الخادم رمز جلسة صالحاً.');
          }
          tokenStorage.setToken(sanctumToken);

          let verifiedUser = res?.data?.user || res?.user || {};
          try {
            const meRes = await authApi.getCurrentUser();
            if (meRes?.data) verifiedUser = meRes.data;
          } catch {
            // الاحتفاظ ببيانات المستخدم المرجعة من /auth/social
          }

          const mapped = mapApiUser(verifiedUser, {
            avatar: fbUser.photoURL || '',
            photoURL: fbUser.photoURL || '',
            provider: providerName,
          });

          setUser(mapped);
          setAuthPromptMessage('');
          setIsAuthModalOpen(false);
          return { success: true, user: mapped };
        } catch (backendErr) {
          // إنهاء جلسة Firebase فوراً إذا رفض Laravel الحساب (مثل 403 لمزارع/مشرف أو 409/422)
          try {
            await firebaseSignOut(auth);
          } catch {
            // تجاهل
          }
          tokenStorage.removeToken();
          return {
            success: false,
            error: backendErr?.message || (isEnglish ? `${label} authentication rejected by server.` : `رفض الخادم تسجيل الدخول عبر ${label}.`),
            status: backendErr?.status,
          };
        }
      }

      // وضع المحاكاة المحلية فقط
      const fullDisplayName = fbUser.displayName || (isEnglish ? `${label} User` : `مستخدم ${label}`);
      const nameParts = fullDisplayName.trim().split(/\s+/);
      const mockSocialUser = {
        id: fbUser.uid || `USR-SOC-${Date.now().toString().slice(-4)}`,
        uid: fbUser.uid,
        name: fullDisplayName,
        first_name: nameParts[0] || '',
        last_name: nameParts.slice(1).join(' ') || '',
        email: fbUser.email || '',
        emailOrPhone: fbUser.email || fbUser.phoneNumber || '',
        phone: fbUser.phoneNumber || '',
        avatar: fbUser.photoURL || '',
        photoURL: fbUser.photoURL || '',
        role: 'buyer',
        isFarmerPartner: false,
        provider: providerName,
      };

      setUser(mockSocialUser);
      setAuthPromptMessage('');
      setIsAuthModalOpen(false);
      return { success: true, user: mockSocialUser };
    } catch (err) {
      console.warn(`Firebase ${label} Auth error:`, err?.code, err?.message);

      let friendlyMessage = isEnglish
        ? `An unexpected error occurred during ${label} sign-in.`
        : `حدث خطأ غير متوقع أثناء تسجيل الدخول عبر ${label}.`;

      if (err?.code === 'auth/popup-closed-by-user') {
        friendlyMessage = isEnglish
          ? 'Sign-in window was closed before completion.'
          : 'تم إغلاق نافذة تسجيل الدخول قبل إكمال العملية.';
      } else if (err?.code === 'auth/cancelled-popup-request') {
        friendlyMessage = isEnglish
          ? 'Sign-in request was cancelled.'
          : 'تم إلغاء طلب تسجيل الدخول.';
      } else if (err?.code === 'auth/popup-blocked') {
        friendlyMessage = isEnglish
          ? 'Pop-up window was blocked by your browser. Please allow pop-ups.'
          : 'تم حظر النافذة المنبثقة من قِبل المتصفح. يرجى السماح بالنوافذ المنبثقة.';
      } else if (err?.code === 'auth/account-exists-with-different-credential') {
        friendlyMessage = isEnglish
          ? 'An account already exists with this email using a different sign-in method.'
          : 'يوجد حساب مسجل بهذا البريد الإلكتروني باستخدام طريقة دخول أخرى.';
      } else if (err?.code === 'auth/unauthorized-domain') {
        friendlyMessage = isEnglish
          ? 'This domain is not authorized in Firebase Console settings.'
          : 'نطاق الموقع غير مصرح به في إعدادات Firebase Console.';
      } else if (err?.code === 'auth/network-request-failed') {
        friendlyMessage = isEnglish
          ? 'Network error. Please check your internet connection.'
          : 'تعذر الاتصال بالإنترنت، يرجى التحقق من الشبكة والمحاولة مجدداً.';
      } else if (err?.message && !err?.code) {
        friendlyMessage = err.message;
      }

      return { success: false, error: friendlyMessage, code: err?.code };
    }
  };

  const loginWithGoogle = (isEnglish = false) =>
    loginWithSocialProvider('google', googleProvider, isEnglish);

  const loginWithFacebook = (isEnglish = false) =>
    loginWithSocialProvider('facebook', facebookProvider, isEnglish);

  const logout = async () => {
    if (!USE_MOCK_API) {
      try {
        await authApi.logout();
      } catch (error) {
        console.warn('تعذر تسجيل الخروج من خادم الـ API:', error);
      } finally {
        tokenStorage.removeToken();
      }
    }

    try {
      if (isFirebaseConfigured && auth) {
        await firebaseSignOut(auth);
      }
    } catch (error) {
      console.warn('تعذر تسجيل الخروج من Firebase:', error);
    } finally {
      setUser(null);
      setAuthPromptMessage('');
    }
  };

  const requireAuth = (callback, promptMessage = '') => {
    if (user) {
      if (typeof callback === 'function') {
        callback(user);
      }
    } else {
      if (promptMessage) {
        setAuthPromptMessage(promptMessage);
      }
      setIsAuthModalOpen(true);
    }
  };

  const openAuthModal = (message = '') => {
    setAuthPromptMessage(message);
    setIsAuthModalOpen(true);
  };

  const closeAuthModal = () => {
    setAuthPromptMessage('');
    setIsAuthModalOpen(false);
  };

  const isAdmin = user?.role === 'admin';

  const value = {
    user,
    isAuthenticated: Boolean(user),
    isAdmin,
    isAuthModalOpen,
    authPromptMessage,
    isMockMode: USE_MOCK_API,
    login,
    register,
    loginWithGoogle,
    loginWithFacebook,
    logout,
    requireAuth,
    openAuthModal,
    closeAuthModal,
  };

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error('useAuth must be used within an AuthProvider');
  }
  return context;
}

export default AuthContext;
