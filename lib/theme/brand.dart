import 'package:flutter/material.dart';

/// The site's own palette, taken from its visitor modal and stylesheets:
/// deep maroon (#8B0000) shading to #B22222, gold (#FFD700) on near-black.
class Brand {
  Brand._();

  static const Color maroon = Color(0xFF8B0000);
  static const Color maroonBright = Color(0xFFB22222);
  static const Color maroonDark = Color(0xFF5A0000);
  static const Color gold = Color(0xFFFFD700);
  static const Color black = Color(0xFF050505);
  static const Color surface = Color(0xFF101010);
  static const Color card = Color(0xFF181818);
  static const Color field = Color(0xFF222222);
  static const Color line = Color(0xFF333333);
  static const Color textDim = Color(0xFFAAAAAA);
  static const Color danger = Color(0xFFFF5252);

  static const LinearGradient maroonButton = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[maroon, maroonBright],
  );

  static const LinearGradient goldEdge = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0x59FFD700), Color(0x1A8B0000)],
  );

  /// The scrim a hero sits on: clear at the top so the art reads, solid at the
  /// base so the title and buttons do.
  static const LinearGradient heroScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      Color(0x40050505),
      Color(0x00050505),
      Color(0xB3050505),
      Color(0xFF050505),
    ],
    stops: <double>[0.0, 0.3, 0.74, 1.0],
  );

  /// The dark scrim that lets text sit over artwork.
  static const LinearGradient posterScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0x00000000), Color(0xCC000000), Color(0xFF000000)],
    stops: <double>[0.35, 0.8, 1],
  );

  static const String fontFamily = 'Cairo';

  static ThemeData theme({Brightness brightness = Brightness.dark}) {
    final dark = brightness == Brightness.dark;
    final scheme = dark
        ? const ColorScheme.dark(
            primary: gold,
            onPrimary: black,
            secondary: maroonBright,
            onSecondary: Colors.white,
            surface: surface,
            onSurface: Colors.white,
            error: danger,
            onError: Colors.black,
          )
        : const ColorScheme.light(
            primary: maroon,
            onPrimary: Colors.white,
            secondary: maroonBright,
            onSecondary: Colors.white,
            surface: Color(0xFFFBF7F0),
            onSurface: Color(0xFF151515),
            error: danger,
            onError: Colors.white,
          );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: dark ? black : const Color(0xFFFBF7F0),
    );
    final text = base.textTheme.apply(
      fontFamily: fontFamily,
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    return base.copyWith(
      textTheme: text.copyWith(
        headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w900, letterSpacing: 0.2),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        bodyMedium: text.bodyMedium?.copyWith(height: 1.5),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: scheme.onSurface,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: maroon,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w700, fontSize: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: gold,
          side: const BorderSide(color: Color(0x59FFD700)),
          minimumSize: const Size.fromHeight(50),
          textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: gold),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? field : Colors.white,
        hintStyle: TextStyle(color: dark ? const Color(0xFF777777) : const Color(0xFF9A9A9A)),
        labelStyle: const TextStyle(color: textDim),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: dark ? line : const Color(0xFFE2DCD2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: dark ? line : const Color(0xFFE2DCD2)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: gold, width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: dark ? card : const Color(0xFF2A2020),
        contentTextStyle: const TextStyle(fontFamily: fontFamily, color: Colors.white),
        behavior: SnackBarBehavior.floating,
      ),
      dividerColor: line,
    );
  }
}
