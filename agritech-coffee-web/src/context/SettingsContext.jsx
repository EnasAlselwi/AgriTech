import { createContext, useContext, useState, useEffect, useCallback } from 'react';
import translations from '../data/translations';
import { USE_MOCK_API, settingsApi } from '../services/api';
import { SITE_CONFIG } from '../config/siteConfig';

const STORAGE_KEY = 'agritech_settings';

const DEFAULT_SETTINGS = {
  themeMode: 'light', // 'light' | 'dark'
  language: 'ar', // 'ar' | 'en'
  colorTheme: 'agritech', // 'agritech' | 'roasted' | 'obsidian'
  heroBackground: 'ambient', // 'ambient' | 'particles' | 'minimal'
  buttonStyle: 'soft', // 'soft' | 'pill' | 'sharp'
  loaderStyle: 'logo', // 'logo' | 'bar' | 'none'
  enableFlyToCart: false,
  enableCard3DTilt: false,
};

const SettingsContext = createContext(null);

export function SettingsProvider({ children }) {
  const [settings, setSettings] = useState(() => {
    try {
      const saved = localStorage.getItem(STORAGE_KEY);
      if (saved) {
        const parsed = JSON.parse(saved);
        return {
          ...DEFAULT_SETTINGS,
          ...parsed,
          themeMode: parsed.themeMode || 'light',
          enableFlyToCart: false,
          enableCard3DTilt: false,
        };
      }
    } catch {
      // الاعتماد على القيم الافتراضية عند تعذر القراءة
    }
    return DEFAULT_SETTINGS;
  });

  const [isSettingsOpen, setIsSettingsOpen] = useState(false);

  // سعر الصرف الحي (USD -> YER) القادم من Laravel GET /api/v1/settings/exchange-rate
  // لا يتم افتراض أو تثبيت 250 أبداً في الوضع الحي
  const [exchangeRate, setExchangeRate] = useState(null);
  const [exchangeRateStatus, setExchangeRateStatus] = useState(
    USE_MOCK_API ? 'unavailable' : 'loading'
  );
  const [exchangeRateEffectiveAt, setExchangeRateEffectiveAt] = useState(null);

  const refreshExchangeRate = useCallback(async () => {
    if (USE_MOCK_API) {
      setExchangeRate(null);
      setExchangeRateStatus('unavailable');
      return null;
    }

    setExchangeRateStatus('loading');
    try {
      const result = await settingsApi.getExchangeRate();
      if (result?.rate && result.rate > 0) {
        setExchangeRate(result.rate);
        setExchangeRateEffectiveAt(result.effectiveAt || null);
        setExchangeRateStatus('ready');
        return result.rate;
      }
      setExchangeRate(null);
      setExchangeRateStatus('unavailable');
      return null;
    } catch (err) {
      console.warn('تعذر جلب سعر الصرف من خادم Laravel:', err?.message);
      setExchangeRate(null);
      setExchangeRateStatus('unavailable');
      return null;
    }
  }, []);

  // جلب سعر الصرف مرة واحدة عند بدء التطبيق في الوضع الحي
  useEffect(() => {
    if (USE_MOCK_API) return;
    let isMounted = true;

    settingsApi
      .getExchangeRate()
      .then((result) => {
        if (!isMounted) return;
        if (result?.rate && result.rate > 0) {
          setExchangeRate(result.rate);
          setExchangeRateEffectiveAt(result.effectiveAt || null);
          setExchangeRateStatus('ready');
        } else {
          setExchangeRate(null);
          setExchangeRateStatus('unavailable');
        }
      })
      .catch((err) => {
        console.warn('تعذر جلب سعر الصرف من خادم Laravel:', err?.message);
        if (isMounted) {
          setExchangeRate(null);
          setExchangeRateStatus('unavailable');
        }
      });

    return () => {
      isMounted = false;
    };
  }, []);

  // دوال تحويل الأسعار باستخدام سعر الصرف القادم من الخادم فقط
  const convertUsdToYer = useCallback(
    (usdAmount) => {
      const amount = Number(usdAmount);
      if (!Number.isFinite(amount) || !exchangeRate || exchangeRate <= 0) {
        return null;
      }
      return Math.round(amount * exchangeRate);
    },
    [exchangeRate]
  );

  const convertYerToUsd = useCallback(
    (yerAmount) => {
      const amount = Number(yerAmount);
      if (!Number.isFinite(amount) || !exchangeRate || exchangeRate <= 0) {
        return null;
      }
      return Number((amount / exchangeRate).toFixed(2));
    },
    [exchangeRate]
  );

  // تطبيق الإعدادات على عنصر الجذر وحفظها في localStorage
  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(settings));
    } catch {
      // تجاهل أخطاء مساحة التخزين
    }

    const root = document.documentElement;
    if (settings.themeMode === 'dark') {
      root.classList.add('dark');
    } else {
      root.classList.remove('dark');
    }

    root.setAttribute('lang', settings.language);
    root.setAttribute('dir', settings.language === 'ar' ? 'rtl' : 'ltr');
    root.setAttribute('data-theme', settings.colorTheme);
    root.setAttribute('data-btn-style', settings.buttonStyle);
  }, [settings]);

  const updateSetting = (key, value) => {
    setSettings((prev) => ({
      ...prev,
      [key]: value,
    }));
  };

  const resetSettings = () => {
    setSettings(DEFAULT_SETTINGS);
  };

  const openSettings = () => setIsSettingsOpen(true);
  const closeSettings = () => setIsSettingsOpen(false);
  const toggleSettings = () => setIsSettingsOpen((prev) => !prev);

  const isEnglish = settings.language === 'en';

  const t = (path) => {
    if (!path) return '';
    const lang = settings.language === 'en' ? 'en' : 'ar';
    const keys = path.split('.');

    let current = translations[lang];
    for (const key of keys) {
      if (current && current[key] !== undefined) {
        current = current[key];
      } else {
        let fallback = translations['ar'];
        for (const fbKey of keys) {
          if (fallback && fallback[fbKey] !== undefined) {
            fallback = fallback[fbKey];
          } else {
            return path;
          }
        }
        return fallback;
      }
    }
    return current;
  };

  const updateAdminSettings = async (customPayload) => {
    const payload = customPayload || {
      theme: settings.themeMode,
      platform_name: settings.platform_name || SITE_CONFIG.brand.name,
    };

    if (!USE_MOCK_API) {
      try {
        await settingsApi.updateAdmin(payload);
      } catch (err) {
        console.warn('تعذر حفظ الإعدادات في خادم Laravel:', err?.message);
      }
    }
  };

  return (
    <SettingsContext.Provider
      value={{
        settings,
        updateSetting,
        updateAdminSettings,
        resetSettings,
        isSettingsOpen,
        openSettings,
        closeSettings,
        toggleSettings,
        t,
        isEnglish,
        exchangeRate,
        exchangeRateStatus,
        exchangeRateEffectiveAt,
        refreshExchangeRate,
        convertUsdToYer,
        convertYerToUsd,
      }}
    >
      {children}
    </SettingsContext.Provider>
  );
}

export function useSettings() {
  const context = useContext(SettingsContext);
  if (!context) {
    throw new Error('useSettings يجب استخدامه داخل SettingsProvider');
  }
  return context;
}
