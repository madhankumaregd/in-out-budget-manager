import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User-selectable typography scale presets for readability adaptability.
enum AppTextScaleOption {
  compact('Compact', 0.90),
  standard('Default', 1.00),
  comfortable('Large', 1.15),
  extraLarge('Extra', 1.30);

  final String label;
  final double scale;
  const AppTextScaleOption(this.label, this.scale);

  String get percentageLabel => '${(scale * 100).round()}%';

  static AppTextScaleOption fromName(String? raw) {
    switch (raw) {
      case 'compact':
        return AppTextScaleOption.compact;
      case 'comfortable':
        return AppTextScaleOption.comfortable;
      case 'extraLarge':
        return AppTextScaleOption.extraLarge;
      case 'standard':
      default:
        return AppTextScaleOption.standard;
    }
  }
}

class ThemeProvider extends ChangeNotifier {
  static const String _prefKey = 'app_theme_mode';
  static const String _textScalePrefKey = 'app_text_scale';
  static const String _pendingNewAccountDefaultsKey =
      'pending_new_account_ui_defaults';

  ThemeMode _themeMode = ThemeMode.system;
  AppTextScaleOption _textScaleOption = AppTextScaleOption.standard;
  bool? _transitionOverlayDarkOverride;

  ThemeMode get themeMode => _themeMode;
  AppTextScaleOption get textScaleOption => _textScaleOption;
  double get textScale => _textScaleOption.scale;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  bool get isEffectiveDark {
    if (_themeMode == ThemeMode.dark) return true;
    if (_themeMode == ThemeMode.light) return false;
    return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
  }

  bool isDark(BuildContext context) {
    if (_themeMode == ThemeMode.dark) return true;
    if (_themeMode == ThemeMode.light) return false;
    return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
  }

  /// Holds the previous system bar icon brightness during circular theme burst
  /// until the reveal sweeps past the status bar area.
  bool effectiveSystemOverlayDark(BuildContext context) =>
      _transitionOverlayDarkOverride ?? isDark(context);

  void setTransitionOverlayDark(bool? value) {
    if (_transitionOverlayDarkOverride == value) return;
    _transitionOverlayDarkOverride = value;
    notifyListeners();
  }

  ThemeProvider() {
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved == 'dark') {
        _themeMode = ThemeMode.dark;
      } else if (saved == 'light') {
        _themeMode = ThemeMode.light;
      } else {
        _themeMode = ThemeMode.system;
      }

      _textScaleOption =
          AppTextScaleOption.fromName(prefs.getString(_textScalePrefKey));

      final hasPendingDefaults =
          prefs.getBool(_pendingNewAccountDefaultsKey) ?? false;
      if (hasPendingDefaults) {
        _themeMode = ThemeMode.system;
        _textScaleOption = AppTextScaleOption.standard;
        await prefs.setString(_prefKey, 'system');
        await prefs.setString(_textScalePrefKey, AppTextScaleOption.standard.name);
        await prefs.remove(_pendingNewAccountDefaultsKey);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      String val = 'light';
      if (mode == ThemeMode.dark) val = 'dark';
      if (mode == ThemeMode.system) val = 'system';
      await prefs.setString(_prefKey, val);
    } catch (_) {}
  }

  Future<void> setTextScaleOption(AppTextScaleOption option) async {
    if (_textScaleOption == option) return;
    _textScaleOption = option;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_textScalePrefKey, option.name);
    } catch (_) {}
  }

  /// Flags that a brand-new account was just created so the first authenticated
  /// entry resets Theme = System and Text Size = Default once.
  static Future<void> markPendingNewAccountDefaults() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_pendingNewAccountDefaultsKey, true);
    } catch (_) {}
  }

  /// Resets appearance to System theme and Default (1.0x) text scale.
  Future<void> resetToSystemDefaults() async {
    _themeMode = ThemeMode.system;
    _textScaleOption = AppTextScaleOption.standard;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, 'system');
      await prefs.setString(
        _textScalePrefKey,
        AppTextScaleOption.standard.name,
      );
      await prefs.remove(_pendingNewAccountDefaultsKey);
    } catch (_) {}
  }

  /// Applies System + Default UI settings once after new-account creation.
  Future<bool> consumePendingNewAccountDefaults() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getBool(_pendingNewAccountDefaultsKey) ?? false;
      if (!pending) return false;
      await resetToSystemDefaults();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> toggleTheme([BuildContext? context]) async {
    final currentlyDark =
        context != null ? isDark(context) : isEffectiveDark;
    await setThemeMode(currentlyDark ? ThemeMode.light : ThemeMode.dark);
  }
}
