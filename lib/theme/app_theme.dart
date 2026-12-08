import 'package:flutter/material.dart';

/// Colours and type taken from the site itself: `--primary: #8B0000`,
/// `--secondary: #B22222`, `--accent: #FFD700`, on black.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF8B0000);
  static const Color secondary = Color(0xFFB22222);
  static const Color accent = Color(0xFFFFD700);

  static const Color darkBackground = Color(0xFF0B0B0D);
  static const Color darkSurface = Color(0xFF16161A);
  static const Color darkElevated = Color(0xFF1F1F25);

  static const Color lightBackground = Color(0xFFF6F4F1);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightElevated = Color(0xFFEDE9E4);
}

class AppTheme {
  AppTheme._();

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppColors.secondary,
      onPrimary: Colors.white,
      secondary: AppColors.accent,
      onSecondary: Colors.black,
      surface: AppColors.darkSurface,
      onSurface: const Color(0xFFF2F2F2),
      error: const Color(0xFFFF6B6B),
    );
    return _build(scheme, AppColors.darkBackground);
  }

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: const Color(0xFF8A6D00),
      onSecondary: Colors.white,
      surface: AppColors.lightSurface,
      onSurface: const Color(0xFF1A1A1A),
    );
    return _build(scheme, AppColors.lightBackground);
  }

  static ThemeData _build(ColorScheme scheme, Color scaffold) {
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    return base.copyWith(
      scaffoldBackgroundColor: scaffold,
      splashFactory: InkSparkle.splashFactory,
      textTheme: base.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.surface,
        contentTextStyle: TextStyle(color: scheme.onSurface),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.secondary),
    );
  }
}
