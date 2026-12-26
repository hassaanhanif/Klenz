import 'package:flutter/material.dart';

/// KLENZ Central Design System — Google Sans Global Typography
/// with refined positive letter spacing & balanced line heights.
class KlenzColors {
  KlenzColors._();

  static const Color ink = Color(0xFF0B1230);
  static const Color blue = Color(0xFF2F4BFF);
  static const Color blueLight = Color(0xFF5B73FF);
  static const Color soft = Color(0xFFE6EBFF);
  static const Color bg = Color(0xFFF3F5FF);
  static const Color white = Color(0xFFFFFFFF);
  static const Color lime = Color(0xFFCFFF4D);
  static const Color muted = Color(0xFF5A6180);
  static const Color navMuted = Color(0xFFAEB6E8);

  // Severity chips
  static const Color highBg = Color(0xFFFFE3E8);
  static const Color highText = Color(0xFFB3203F);

  static const Color missingBg = Color(0xFFFFF1D6);
  static const Color missingText = Color(0xFF8A5A00);

  static const Color checkBg = Color(0xFFE6EBFF);
  static const Color checkText = Color(0xFF2338C9);

  static const Color readyBg = Color(0xFFE3F9B8);
  static const Color readyText = Color(0xFF2F5A00);

  // Compatibility aliases
  static const Color background = bg;
  static const Color surface = white;
  static const Color primary = blue;
  static const Color primaryDark = Color(0xFF1D35D6);
  static const Color primaryLight = soft;
  static const Color primarySoft = Color(0xFFD6DEFF);
  static const Color dashedBorder = Color(0xFFB9C6FF);
  static const Color navy = ink;
  static const Color charcoal = ink;
  static const Color slate = muted;
  static const Color divider = Color(0xFFE5EAFF);
  static const Color reviewBg = missingBg;
  static const Color reviewText = missingText;
  static const Color activeBg = checkBg;
  static const Color activeText = checkText;
  static const Color flaggedBg = highBg;
  static const Color flaggedText = highText;
  static const Color shadow = Color(0x142F4BFF);
}

class KlenzRadii {
  KlenzRadii._();

  static const double card = 24;
  static const double hero = 32;
  static const double pill = 999;
  static const double iconTile = 14;
  static const double input = 20;
}

class KlenzSpacing {
  KlenzSpacing._();

  static const double side = 20;
  static const double gapSm = 10;
  static const double gap = 14;
  static const double gapLg = 20;
}

class KlenzTheme {
  KlenzTheme._();

  static const String fontFamily = 'GoogleSans';

  static List<BoxShadow> get cardShadow => const [
        BoxShadow(
          color: Color(0x142F4BFF),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
      ];

  static List<BoxShadow> get buttonShadow => const [
        BoxShadow(
          color: Color(0x2E2F4BFF),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
      ];

  /// Map requested weight cleanly onto our bundled Google Sans faces (400 / 500 / 700).
  static FontWeight _snapWeight(FontWeight w) {
    if (w.value >= FontWeight.w700.value) return FontWeight.w700;
    if (w.value >= FontWeight.w500.value) return FontWeight.w500;
    return FontWeight.w400;
  }

  static TextStyle heading(
    double size, {
    Color color = KlenzColors.ink,
    double? height,
    double? letterSpacing,
  }) {
    final isLarge = size >= 24;
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: FontWeight.w700,
      color: color,
      height: height ?? (isLarge ? 1.22 : 1.26),
      letterSpacing: letterSpacing ?? (isLarge ? 0.12 : 0.18),
    );
  }

  static TextStyle body(
    double size, {
    Color color = KlenzColors.muted,
    FontWeight weight = FontWeight.w400,
    double? height,
    double? letterSpacing,
  }) {
    final isSmall = size <= 12.5;
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: _snapWeight(weight),
      color: color,
      height: height ?? (isSmall ? 1.38 : 1.48),
      letterSpacing: letterSpacing ?? (isSmall ? 0.25 : 0.12),
    );
  }

  static TextStyle button(
    double size, {
    Color color = KlenzColors.white,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: FontWeight.w500,
      color: color,
      height: 1.2,
      letterSpacing: 0.28,
    );
  }

  static ThemeData get lightTheme {
    final textTheme = TextTheme(
      displayLarge: heading(34, letterSpacing: 0.08, height: 1.18),
      displayMedium: heading(30, letterSpacing: 0.1, height: 1.2),
      displaySmall: heading(26, letterSpacing: 0.12, height: 1.22),
      headlineLarge: heading(28, letterSpacing: 0.12, height: 1.2),
      headlineMedium: heading(24, letterSpacing: 0.14, height: 1.22),
      headlineSmall: heading(20, letterSpacing: 0.18, height: 1.25),
      titleLarge: heading(18, letterSpacing: 0.18, height: 1.26),
      titleMedium: body(15, color: KlenzColors.ink, weight: FontWeight.w500, letterSpacing: 0.15),
      titleSmall: body(13.5, color: KlenzColors.ink, weight: FontWeight.w500, letterSpacing: 0.18),
      bodyLarge: body(15, color: KlenzColors.ink, weight: FontWeight.w400, letterSpacing: 0.12),
      bodyMedium: body(14, color: KlenzColors.muted, weight: FontWeight.w400, letterSpacing: 0.12),
      bodySmall: body(12, color: KlenzColors.muted, weight: FontWeight.w400, letterSpacing: 0.22),
      labelLarge: button(14.5, color: KlenzColors.ink),
      labelMedium: body(12.5, color: KlenzColors.ink, weight: FontWeight.w500, letterSpacing: 0.24),
      labelSmall: body(11.5, color: KlenzColors.muted, weight: FontWeight.w500, letterSpacing: 0.28),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: KlenzColors.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: KlenzColors.blue,
        primary: KlenzColors.blue,
        secondary: KlenzColors.lime,
        surface: KlenzColors.white,
        onSurface: KlenzColors.ink,
      ),
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: KlenzColors.ink,
        titleTextStyle: heading(19, color: KlenzColors.ink, letterSpacing: 0.18),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: KlenzColors.white,
        titleTextStyle: heading(20, letterSpacing: 0.16),
        contentTextStyle: body(14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: KlenzColors.ink,
        contentTextStyle: body(13.5, color: KlenzColors.white, weight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        behavior: SnackBarBehavior.floating,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          textStyle: button(15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: button(13.5, color: KlenzColors.blue),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: KlenzColors.white,
        labelStyle: body(13.5, color: KlenzColors.muted, weight: FontWeight.w400),
        hintStyle: body(14, color: KlenzColors.muted.withValues(alpha: 0.78)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KlenzRadii.input),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KlenzRadii.input),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KlenzRadii.input),
          borderSide: const BorderSide(color: KlenzColors.blue, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KlenzRadii.input),
          borderSide: const BorderSide(color: KlenzColors.highText, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KlenzRadii.input),
          borderSide: const BorderSide(color: KlenzColors.highText, width: 1.8),
        ),
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}

String formatPkr(double amount) {
  final s = amount.round().toString();
  final formatted = s.replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]},',
  );
  return 'Rs $formatted';
}
