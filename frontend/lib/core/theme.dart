import 'package:flutter/material.dart';

class AppColors {
  static const blue = Color(0xFF2B5BEA);
  static const navy = Color(0xFF0A1A44);
  static const deepBlue = Color(0xFF1536A8);
  static const flame = Color(0xFFFF7A1A); // decorative accent
  static const orange = Color(0xFFC2410C); // accessible accent for text and controls
  static const mint = Color(0xFF0E9F6E);
  static const danger = Color(0xFFD92D20);
  static const amber = Color(0xFFB45309);
}

/// Text styles carry no colour so they inherit from the theme (light, dark, high contrast).
class AppText {
  static const display = TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.1, letterSpacing: -0.5);
  static const h1 = TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.15, letterSpacing: -0.3);
  static const h2 = TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.2);
  static const h3 = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.25);
  static const body = TextStyle(fontSize: 15, height: 1.4);
  static const bodyBold = TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.4);
  static const small = TextStyle(fontSize: 13, height: 1.35);
  static const label = TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.4);
}

extension AppScheme on ColorScheme {
  bool get isDark => brightness == Brightness.dark;
  Color get cardColor => isDark ? const Color(0xFF151C33) : Colors.white;
  Color get softFill => isDark ? const Color(0xFF1C2542) : const Color(0xFFEAF0FF);
  Color get hairline => isDark ? const Color(0xFF2A3558) : const Color(0xFFE2E8F5);
  Color get muted => isDark ? const Color(0xFFA9B4D0) : const Color(0xFF55608A);
  Color get success => isDark ? const Color(0xFF34D399) : AppColors.mint;
  Color get warning => isDark ? const Color(0xFFFBBF24) : AppColors.amber;
  Color get danger => isDark ? const Color(0xFFF87171) : AppColors.danger;
  Color get accent => isDark ? const Color(0xFFFF9A55) : AppColors.orange;
}

ThemeData buildTheme(Brightness brightness, {bool highContrast = false}) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.blue,
    brightness: brightness,
    contrastLevel: highContrast ? 1.0 : 0.0,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    scaffoldBackgroundColor: isDark ? const Color(0xFF0B1020) : const Color(0xFFF4F6FC),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.linux: ZoomPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: ZoomPageTransitionsBuilder(),
    }),
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
