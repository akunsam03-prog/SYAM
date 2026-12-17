import 'package:flutter/material.dart';

class MmiColors {
  static const Color primary = Color(0xFFFF2E88);
  static const Color primaryDark = Color(0xFF111111);
  static const Color primarySoft = Color(0xFFFFE4F0);
  static const Color accent = Color(0xFFFF4D9D);
  static const Color surface = Color(0xFFFFFBFD);
  static const Color card = Color(0xFFFFFFFF);
  static const Color border = Color(0xFF111111);
  static const Color textDark = Color(0xFF111111);
  static const Color textMuted = Color(0xFF52525B);
}

class MmiTheme {
  static BoxDecoration brutalBox({
    Color color = MmiColors.card,
    double radius = 10,
    double borderWidth = 2,
    double shadowOffset = 4,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: MmiColors.border, width: borderWidth),
      boxShadow: shadowOffset > 0
          ? [
              BoxShadow(
                color: MmiColors.border,
                offset: Offset(shadowOffset, shadowOffset),
                blurRadius: 0,
              ),
            ]
          : null,
    );
  }

  static ThemeData build() {
    final base = ColorScheme.fromSeed(
      seedColor: MmiColors.primary,
      primary: MmiColors.primary,
      secondary: MmiColors.primaryDark,
      surface: MmiColors.surface,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: base,
      scaffoldBackgroundColor: MmiColors.surface,
      appBarTheme: const AppBarTheme(
        backgroundColor: MmiColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: MmiColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: MmiColors.border, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: MmiColors.primary,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: MmiColors.border, width: 2),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: MmiColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: MmiColors.border, width: 2),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: MmiColors.textDark,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          side: const BorderSide(color: MmiColors.border, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: MmiColors.border, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: MmiColors.primary, width: 2),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: MmiColors.border, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: MmiColors.primarySoft,
        side: const BorderSide(color: MmiColors.border, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        labelStyle: const TextStyle(
          color: MmiColors.textDark,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}