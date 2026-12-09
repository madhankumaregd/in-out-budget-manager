import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from "react";
import { PENDING_NEW_ACCOUNT_KEY } from "../utils/themeConstants";

const THEME_STORAGE_KEY = "in_out_theme_mode";
const TEXT_SCALE_STORAGE_KEY = "in_out_text_scale";

const VALID_THEME_MODES = new Set(["light", "dark", "system"]);
const VALID_SCALES = new Set(["0.9", "1", "1.15", "1.25", "1.3"]);

const readSavedThemeMode = () => {
  try {
    const raw = localStorage.getItem(THEME_STORAGE_KEY);
    return VALID_THEME_MODES.has(raw) ? raw : "system";
  } catch {
    return "system";
  }
};

const readSavedTextScale = () => {
  try {
    const raw = localStorage.getItem(TEXT_SCALE_STORAGE_KEY);
    if (raw === "1.25") return "1.3";
    return VALID_SCALES.has(raw) ? raw : "1";
  } catch {
    return "1";
  }
};

const ThemeContext = createContext({
  themeMode: "system",
  resolvedTheme: "light",
  isDark: false,
  textScale: "1",
  setThemeMode: () => {},
  setTextScale: () => {},
  resetToSystemDefaults: () => {},
  consumePendingNewAccountDefaults: () => false,
});

// eslint-disable-next-line react-refresh/only-export-components
export const useTheme = () => useContext(ThemeContext);

export const ThemeProvider = ({ children }) => {
  const [themeMode, setThemeModeState] = useState(readSavedThemeMode);
  const [textScale, setTextScaleState] = useState(readSavedTextScale);
  const [systemPrefersDark, setSystemPrefersDark] = useState(() => {
    if (typeof window === "undefined" || !window.matchMedia) return false;
    return window.matchMedia("(prefers-color-scheme: dark)").matches;
  });

  useEffect(() => {
    if (typeof window === "undefined" || !window.matchMedia) return;
    const mediaQuery = window.matchMedia("(prefers-color-scheme: dark)");
    const handleChange = (event) => setSystemPrefersDark(event.matches);

    if (mediaQuery.addEventListener) {
      mediaQuery.addEventListener("change", handleChange);
    } else {
      mediaQuery.addListener(handleChange);
    }
    return () => {
      if (mediaQuery.removeEventListener) {
        mediaQuery.removeEventListener("change", handleChange);
      } else {
        mediaQuery.removeListener(handleChange);
      }
    };
  }, []);

  const resolvedTheme =
    themeMode === "system"
      ? systemPrefersDark
        ? "dark"
        : "light"
      : themeMode;
  const isDark = resolvedTheme === "dark";

  useEffect(() => {
    try {
      localStorage.setItem(THEME_STORAGE_KEY, themeMode);
    } catch {
      // Ignore storage error
    }
    const root = document.documentElement;
    if (root) {
      root.classList.toggle("dark", isDark);
      root.style.colorScheme = isDark ? "dark" : "light";
    }
  }, [themeMode, isDark]);

  useEffect(() => {
    const normalized = VALID_SCALES.has(textScale) ? textScale : "1";
    try {
      localStorage.setItem(TEXT_SCALE_STORAGE_KEY, normalized);
    } catch {
      // Ignore storage error
    }
    const root = document.documentElement;
    if (root) {
      const px = Math.round(16 * parseFloat(normalized) * 10) / 10;
      root.style.fontSize = `${px}px`;
    }
  }, [textScale]);

  const setThemeMode = useCallback((mode) => {
    setThemeModeState(VALID_THEME_MODES.has(mode) ? mode : "system");
  }, []);

  const setTextScale = useCallback((scale) => {
    const normalized = scale === "1.25" ? "1.3" : scale;
    setTextScaleState(VALID_SCALES.has(normalized) ? normalized : "1");
  }, []);

  const resetToSystemDefaults = useCallback(() => {
    setThemeModeState("system");
    setTextScaleState("1");
    try {
      localStorage.setItem(THEME_STORAGE_KEY, "system");
      localStorage.setItem(TEXT_SCALE_STORAGE_KEY, "1");
      localStorage.removeItem(PENDING_NEW_ACCOUNT_KEY);
    } catch {
      // Ignore storage error
    }
  }, []);

  const consumePendingNewAccountDefaults = useCallback(() => {
    try {
      if (localStorage.getItem(PENDING_NEW_ACCOUNT_KEY) !== "1") {
        return false;
      }
      resetToSystemDefaults();
      return true;
    } catch {
      return false;
    }
  }, [resetToSystemDefaults]);

  const value = useMemo(
    () => ({
      themeMode,
      resolvedTheme,
      isDark,
      textScale,
      setThemeMode,
      setTextScale,
      resetToSystemDefaults,
      consumePendingNewAccountDefaults,
    }),
    [
      themeMode,
      resolvedTheme,
      isDark,
      textScale,
      setThemeMode,
      setTextScale,
      resetToSystemDefaults,
      consumePendingNewAccountDefaults,
    ]
  );

  return (
    <ThemeContext.Provider value={value}>{children}</ThemeContext.Provider>
  );
};
