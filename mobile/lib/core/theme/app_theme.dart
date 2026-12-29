import 'package:flutter/material.dart';

class AppTheme {
  // Core Aurora Cyber-Cyan & Midnight Navy palette (matched to design reference)
  static const Color bgDark = Color(0xFF0A1124);
  static const Color bgDarkSurface = Color(0xFF111A33);
  static const Color cyanGlow = Color(0xFF22D3EE);
  static const Color cyanMid = Color(0xFF14A8BA);
  static const Color cyanDeep = Color(0xFF0E7490);
  static const Color violetGlow = Color(0xFF6B21A8);
  static const Color indigoGlow = Color(0xFF1E3A8A);

  static const Color bgLight = Color(0xFFEFF7FA);
  static const Color primarySeed = Color(0xFF0FA3B8);

  static const List<String> fontFallback = ['NotoSansKhmer', 'NotoSans'];

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: cyanGlow,
      brightness: Brightness.dark,
      surface: bgDark,
      primary: cyanGlow,
      onPrimary: const Color(0xFF041C24),
      secondary: const Color(0xFF38BDF8),
      tertiary: const Color(0xFFA855F7),
      error: const Color(0xFFF87171),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      colorScheme: scheme,
      fontFamily: 'NotoSansKhmer',
      fontFamilyFallback: fontFallback,
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white.withValues(alpha: 0.06),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.06),
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.50)),
        labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.78)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: cyanGlow, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: cyanMid,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return cyanMid.withValues(alpha: 0.35);
            }
            return Colors.white.withValues(alpha: 0.06);
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return Colors.white;
            }
            return Colors.white.withValues(alpha: 0.75);
          }),
          side: WidgetStatePropertyAll(
            BorderSide(color: Colors.white.withValues(alpha: 0.18)),
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: cyanGlow,
        labelColor: cyanGlow,
        unselectedLabelColor: Colors.white.withValues(alpha: 0.65),
        dividerColor: Colors.white.withValues(alpha: 0.10),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF0B1328).withValues(alpha: 0.94),
        indicatorColor: cyanMid.withValues(alpha: 0.28),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: cyanGlow);
          }
          return IconThemeData(color: Colors.white.withValues(alpha: 0.65));
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: cyanGlow,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontFamily: 'NotoSansKhmer',
            );
          }
          return TextStyle(
            color: Colors.white.withValues(alpha: 0.65),
            fontSize: 11,
            fontFamily: 'NotoSansKhmer',
          );
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF121C38),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF121C38),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.08),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dividerColor: Colors.white.withValues(alpha: 0.10),
    );
  }

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: primarySeed,
      brightness: Brightness.light,
      surface: bgLight,
      primary: const Color(0xFF0C8CA0),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: bgLight,
      colorScheme: scheme,
      fontFamily: 'NotoSansKhmer',
      fontFamilyFallback: fontFallback,
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Color(0xFF0B1F33),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white.withValues(alpha: 0.85),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: const Color(0xFF0C8CA0).withValues(alpha: 0.16)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.88),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: const Color(0xFF0C8CA0).withValues(alpha: 0.22)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF0C8CA0),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
      ),
    );
  }

  static Color riskColor(String? level) {
    switch (level) {
      case 'critical':
        return const Color(0xFFEF4444);
      case 'high':
        return const Color(0xFFF97316);
      case 'suspicious':
        return const Color(0xFFF59E0B);
      case 'low':
        return const Color(0xFF2DD4BF);
      default:
        return const Color(0xFF94A3B8);
    }
  }
}
