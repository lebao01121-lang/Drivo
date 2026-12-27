'use client';

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from 'react';
import { Globe } from 'lucide-react';
import { TRANSLATIONS, type Locale, type MarketplaceTranslations } from '@/lib/i18n';

const STORAGE_KEY = 'drivo_locale';

interface LocaleContextValue {
  locale: Locale;
  setLocale: (next: Locale) => void;
  toggleLocale: () => void;
  t: MarketplaceTranslations;
}

const LocaleContext = createContext<LocaleContextValue | null>(null);

function readInitialLocale(): Locale {
  if (typeof window === 'undefined') return 'vi';
  try {
    const stored = window.localStorage.getItem(STORAGE_KEY);
    if (stored === 'en' || stored === 'vi') return stored;
    const cookieMatch = document.cookie.match(/(?:^|;\s*)drivo_locale=(vi|en)/);
    if (cookieMatch?.[1] === 'en' || cookieMatch?.[1] === 'vi') {
      return cookieMatch[1];
    }
  } catch {
    // Ignore storage restriction errors in sandboxed iframes
  }
  return 'vi';
}

export function LocaleProvider({ children }: { children: ReactNode }) {
  const [locale, setLocaleState] = useState<Locale>('vi');

  useEffect(() => {
    const saved = readInitialLocale();
    if (saved !== 'vi') {
      setLocaleState(saved);
    }
  }, []);

  useEffect(() => {
    if (typeof document !== 'undefined') {
      document.documentElement.lang = locale;
      document.cookie = `${STORAGE_KEY}=${locale}; path=/; max-age=31536000; SameSite=Lax`;
    }
    try {
      window.localStorage.setItem(STORAGE_KEY, locale);
    } catch {
      // Ignore storage errors
    }
  }, [locale]);

  const setLocale = useCallback((next: Locale) => {
    setLocaleState(next);
  }, []);

  const toggleLocale = useCallback(() => {
    setLocaleState((prev) => (prev === 'vi' ? 'en' : 'vi'));
  }, []);

  const value = useMemo<LocaleContextValue>(
    () => ({
      locale,
      setLocale,
      toggleLocale,
      t: TRANSLATIONS[locale],
    }),
    [locale, setLocale, toggleLocale],
  );

  return <LocaleContext.Provider value={value}>{children}</LocaleContext.Provider>;
}

export function useLocale(): LocaleContextValue {
  const ctx = useContext(LocaleContext);
  if (!ctx) {
    return {
      locale: 'vi',
      setLocale: () => {},
      toggleLocale: () => {},
      t: TRANSLATIONS.vi,
    };
  }
  return ctx;
}

export function LanguageSwitcher({
  variant = 'light',
}: {
  variant?: 'light' | 'dark';
}) {
  const { locale, setLocale } = useLocale();

  const containerClass =
    variant === 'dark'
      ? 'inline-flex items-center gap-1 rounded-lg border border-slate-700 bg-slate-900 p-0.5 text-[11px] font-bold'
      : 'inline-flex items-center gap-1 rounded-lg border border-slate-200 bg-slate-50 p-0.5 text-[11px] font-bold';

  return (
    <div
      role="group"
      aria-label="Language switcher VI / EN"
      className={containerClass}
    >
      <Globe
        className={`ml-1.5 h-3.5 w-3.5 ${
          variant === 'dark' ? 'text-slate-400' : 'text-slate-500'
        }`}
      />
      <button
        type="button"
        onClick={() => setLocale('vi')}
        aria-pressed={locale === 'vi'}
        className={`rounded-md px-2 py-1 transition ${
          locale === 'vi'
            ? 'bg-drivo-emerald text-white shadow-sm'
            : variant === 'dark'
              ? 'text-slate-300 hover:text-white'
              : 'text-slate-600 hover:text-slate-900'
        }`}
      >
        VI
      </button>
      <button
        type="button"
        onClick={() => setLocale('en')}
        aria-pressed={locale === 'en'}
        className={`rounded-md px-2 py-1 transition ${
          locale === 'en'
            ? 'bg-drivo-blue text-white shadow-sm'
            : variant === 'dark'
              ? 'text-slate-300 hover:text-white'
              : 'text-slate-600 hover:text-slate-900'
        }`}
      >
        EN
      </button>
    </div>
  );
}
