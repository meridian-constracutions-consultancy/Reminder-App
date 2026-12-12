import 'package:flutter/material.dart';

/// Soft-core, classy "Warm Ivory Silk, Frosted Milk & Champagne Brass" palette
/// for Meridian Constructions Reminder App.
class MeridianColors {
  MeridianColors._();

  // Soft Silk Surfaces
  static const Color paperCanvas = Color(0xFFF6F5F0);
  static const Color paperSoft = Color(0xFFEEECE5);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color frostedWhite = Color(0xECFFFFFF);
  static const Color panelTint = Color(0xFFF1F4F9);
  static const Color hoverTint = Color(0xFFE9F0FA);

  // Delicate Hairlines & Ambient Mist
  static const Color gridLine = Color(0xFFE3E8F0);
  static const Color borderSubtle = Color(0xFFDCE3EE);
  static const Color borderAccent = Color(0xFFAABBD1);

  // Velvet Midnight Indigo Ink
  static const Color navyDeep = Color(0xFF172542);
  static const Color navyMid = Color(0xFF253B66);
  static const Color inkPrimary = Color(0xFF14213B);
  static const Color inkSecondary = Color(0xFF4F607A);
  static const Color inkMuted = Color(0xFF7B8BA3);

  // Soft Champagne Brass Accents
  static const Color brass = Color(0xFFC28E3B);
  static const Color brassLight = Color(0xFFDDA852);
  static const Color brassSoftBg = Color(0x1EC28E3B);
  static const Color brassBorder = Color(0x55C28E3B);

  // Soft-Core Semantic Pastels
  static const Color crimsonAlert = Color(0xFFDC3E4B);
  static const Color crimsonBg = Color(0x16DC3E4B);
  static const Color amberTomorrow = Color(0xFFDD7D16);
  static const Color amberBg = Color(0x18DD7D16);
  static const Color tealIntermediate = Color(0xFF128E91);
  static const Color tealBg = Color(0x16128E91);
  static const Color emeraldOk = Color(0xFF159C6F);
  static const Color emeraldBg = Color(0x16159C6F);
  static const Color cyanBlueprint = Color(0xFF3370E6);
  static const Color cyanBg = Color(0x163370E6);
}

/// Adaptive layout sizing across Mobile, Tablet, Laptop, Desktop PC, and TV.
class MeridianBreakpoints {
  MeridianBreakpoints._();

  static bool isMobile(double width) => width < 640;
  static bool isTablet(double width) => width >= 640 && width < 1080;
  static bool isLaptop(double width) => width >= 1080 && width < 1560;
  static bool isTvOrUltrawide(double width) => width >= 1800;

  static double maxContentWidth(double width) {
    if (width >= 1920) return 1640;
    if (width >= 1440) return 1340;
    return width;
  }

  static EdgeInsets screenPadding(double width) {
    if (width < 600) return const EdgeInsets.fromLTRB(14, 14, 14, 24);
    if (width < 1080) return const EdgeInsets.fromLTRB(20, 18, 20, 28);
    if (width < 1680) return const EdgeInsets.fromLTRB(26, 22, 26, 32);
    return const EdgeInsets.fromLTRB(36, 28, 36, 40);
  }
}

class MeridianTheme {
  MeridianTheme._();

  static ThemeData build() {
    const colorScheme = ColorScheme.light(
      primary: MeridianColors.navyDeep,
      onPrimary: Colors.white,
      secondary: MeridianColors.brass,
      onSecondary: Colors.white,
      surface: MeridianColors.cardWhite,
      onSurface: MeridianColors.inkPrimary,
      error: MeridianColors.crimsonAlert,
      onError: Colors.white,
      outline: MeridianColors.borderSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: MeridianColors.paperCanvas,
      canvasColor: MeridianColors.cardWhite,
      cardColor: MeridianColors.cardWhite,
      dividerColor: MeridianColors.borderSubtle,
      splashColor: MeridianColors.brassSoftBg,
      highlightColor: MeridianColors.brassSoftBg,
      fontFamilyFallback: const ['Segoe UI', 'Roboto', 'sans-serif'],
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: MeridianColors.inkPrimary,
        ),
        headlineMedium: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: MeridianColors.inkPrimary,
        ),
        headlineSmall: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.15,
          color: MeridianColors.inkPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
          color: MeridianColors.inkPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w400,
          color: MeridianColors.inkPrimary,
          height: 1.45,
        ),
        bodyMedium: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
          color: MeridianColors.inkSecondary,
          height: 1.42,
        ),
        labelLarge: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: MeridianColors.inkPrimary,
        ),
        labelSmall: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.85,
          color: MeridianColors.inkMuted,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: MeridianColors.frostedWhite,
        foregroundColor: MeridianColors.inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardTheme(
        color: MeridianColors.cardWhite,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: MeridianColors.borderSubtle, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MeridianColors.panelTint,
        hintStyle: const TextStyle(color: MeridianColors.inkMuted, fontSize: 13.5),
        labelStyle: const TextStyle(
          color: MeridianColors.inkSecondary,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: MeridianColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: MeridianColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: MeridianColors.navyDeep, width: 1.7),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: MeridianColors.crimsonAlert),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: MeridianColors.navyDeep,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: MeridianColors.inkPrimary,
          side: const BorderSide(color: MeridianColors.borderAccent),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: MeridianColors.panelTint,
        selectedColor: MeridianColors.brassSoftBg,
        labelStyle: const TextStyle(
          color: MeridianColors.inkPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        side: const BorderSide(color: MeridianColors.borderSubtle),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: MeridianColors.cardWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: MeridianColors.borderSubtle),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: MeridianColors.navyDeep,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
