import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Language and theme, remembered between launches.
class SettingsController extends ChangeNotifier {
  SettingsController({String locale = 'ar', ThemeMode themeMode = ThemeMode.dark})
      : _locale = locale,
        _themeMode = themeMode;

  static const String _localeKey = 'ramadans.locale';
  static const String _themeKey = 'ramadans.theme';

  String _locale;
  ThemeMode _themeMode;

  String get locale => _locale;
  ThemeMode get themeMode => _themeMode;
  bool get isArabic => _locale == 'ar';
  TextDirection get textDirection => isArabic ? TextDirection.rtl : TextDirection.ltr;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedLocale = prefs.getString(_localeKey);
      if (storedLocale == 'ar' || storedLocale == 'en') _locale = storedLocale!;
      final storedTheme = prefs.getString(_themeKey);
      if (storedTheme != null) _themeMode = _themeFromName(storedTheme);
      notifyListeners();
    } catch (_) {
      // Defaults are fine when storage is unavailable.
    }
  }

  Future<void> setLocale(String code) async {
    if (code == _locale) return;
    _locale = code;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_localeKey, code);
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themeKey, _themeName(mode));
    } catch (_) {}
  }

  static ThemeMode _themeFromName(String name) {
    switch (name) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.dark;
    }
  }

  static String _themeName(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.system:
        return 'system';
      case ThemeMode.dark:
        return 'dark';
    }
  }
}
