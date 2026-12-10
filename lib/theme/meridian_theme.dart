import 'package:flutter/material.dart';

/// Light, classy, high-contrast "Warm Ivory Blueprint & Drafting Brass" palette
/// for Meridian Constructions Reminder App.
class MeridianColors {
  MeridianColors._();

  // Light Drafting Paper & Card Surfaces
  static const Color paperCanvas = Color(0xFFF6F4EE);
  static const Color paperSoft = Color(0xFFEEECE4);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color panelTint = Color(0xFFF0F4F9);
  static const Color hoverTint = Color(0xFFE7EEF7);

  // Structural Hairlines & Blueprint Grid
  static const Color gridLine = Color(0xFFDDE5EF);
  static const Color borderSubtle = Color(0xFFD5DFEB);
  static const Color borderAccent = Color(0xFF9EB4CC);

  // Deep Architectural Navy Ink
  static const Color navyDeep = Color(0xFF0F213A);
  static const Color navyMid = Color(0xFF1E3A5F);
  static const Color inkPrimary = Color(0xFF102036);
  static const Color inkSecondary = Color(0xFF475870);
  static const Color inkMuted = Color(0xFF74849B);

  // Drafting Brass & Gold Accents
  static const Color brass = Color(0xFFB88322);
  static const Color brassLight = Color(0xFFD8A443);
  static const Color brassSoftBg = Color(0x1FB88322);
  static const Color brassBorder = Color(0x66B88322);

  // Semantic Urgency & Notification Priorities
  static const Color crimsonAlert = Color(0xFFD9383A);
  static const Color crimsonBg = Color(0x18D9383A);
  static const Color amberTomorrow = Color(0xFFD97706);
  static const Color amberBg = Color(0x1AD97706);
  static const Color tealIntermediate = Color(0xFF0E8A8D);
  static const Color tealBg = Color(0x180E8A8D);
  static const Color emeraldOk = Color(0xFF159A6B);
  static const Color emeraldBg = Color(0x18159A6B);
  static const Color cyanBlueprint = Color(0xFF2563EB);
  static const Color cyanBg = Color(0x182563EB);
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
          letterSpacing: -0.4,
          color: MeridianColors.inkPrimary,
        ),
        headlineMedium: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.25,
          color: MeridianColors.inkPrimary,
        ),
        headlineSmall: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: MeridianColors.inkPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 15,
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
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: MeridianColors.inkSecondary,
          height: 1.4,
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
        backgroundColor: MeridianColors.cardWhite,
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
          borderRadius: BorderRadius.circular(16),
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
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: MeridianColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: MeridianColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: MeridianColors.navyDeep, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: MeridianColors.crimsonAlert),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: MeridianColors.navyDeep,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: MeridianColors.inkPrimary,
          side: const BorderSide(color: MeridianColors.borderAccent),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: MeridianColors.cardWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: MeridianColors.borderSubtle),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: MeridianColors.navyDeep,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
