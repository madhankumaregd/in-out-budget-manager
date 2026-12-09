export const TEXT_SCALE_OPTIONS = [
  { id: "compact", label: "Compact", value: "0.9", pct: "90%" },
  { id: "standard", label: "Default", value: "1", pct: "100%" },
  { id: "comfortable", label: "Large", value: "1.15", pct: "115%" },
  { id: "extraLarge", label: "Extra", value: "1.3", pct: "130%" },
];

export const THEME_OPTIONS = [
  { id: "light", label: "Light" },
  { id: "dark", label: "Dark" },
  { id: "system", label: "System" },
];

export const PENDING_NEW_ACCOUNT_KEY = "in_out_pending_new_account_ui_defaults";

export const markPendingNewAccountDefaults = () => {
  try {
    localStorage.setItem(PENDING_NEW_ACCOUNT_KEY, "1");
  } catch {
    // Ignore storage restriction
  }
};
