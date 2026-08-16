import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF3F6B57);
  static const Color primaryDark = Color(0xFF284A3A);
  static const Color softGreen = Color(0xFFE5EFE8);
  static const Color background = Color(0xFFF7F3EA);
  static const Color surface = Color(0xFFFFFDF8);
  static const Color textPrimary = Color(0xFF222723);
  static const Color textSecondary = Color(0xFF606762);
  static const Color warning = Color(0xFFC96B55);
  static const Color gold = Color(0xFFE0A83F);
  static const Color divider = Color(0xFFE4DED2);

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.light,
        surface: surface,
      ).copyWith(
        primary: primary,
        onPrimary: Colors.white,
        secondary: gold,
        error: warning,
        outline: const Color(0xFF7B827D),
        outlineVariant: divider,
      ),
    );

    return base.copyWith(
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
      ),
      textTheme: base.textTheme.copyWith(
        headlineLarge: const TextStyle(
          fontSize: 32,
          height: 1.2,
          fontWeight: FontWeight.w800,
          color: textPrimary,
        ),
        headlineMedium: const TextStyle(
          fontSize: 27,
          height: 1.3,
          fontWeight: FontWeight.w800,
          color: textPrimary,
        ),
        titleLarge: const TextStyle(
          fontSize: 22,
          height: 1.35,
          fontWeight: FontWeight.w800,
          color: textPrimary,
        ),
        bodyLarge: const TextStyle(
          fontSize: 20,
          height: 1.5,
          color: textPrimary,
        ),
        bodyMedium: const TextStyle(
          fontSize: 18,
          height: 1.5,
          color: textSecondary,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 1.5,
        shadowColor: primary.withValues(alpha: 0.12),
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: divider),
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 58),
          foregroundColor: Colors.white,
          backgroundColor: primary,
          textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 58),
          foregroundColor: primaryDark,
          side: const BorderSide(color: primary, width: 1.5),
          textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        hintStyle: const TextStyle(fontSize: 18, color: textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: primary, width: 2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 82,
        elevation: 4,
        shadowColor: primary.withValues(alpha: 0.12),
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: softGreen,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        iconTheme: const WidgetStatePropertyAll(IconThemeData(size: 27)),
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      dividerTheme: const DividerThemeData(color: divider, thickness: 1),
    );
  }
}
