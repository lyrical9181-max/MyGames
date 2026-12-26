import 'package:flutter/material.dart';

/// 헤이루저 컬러 팔레트 (쨍한 초록 잔디 경마장 + 크림 지면 + 카카오 옐로)
class AppColors {
  AppColors._();

  static const Color grassDark = Color(0xFF1B5E20);
  static const Color grass = Color(0xFF2E7D32);
  static const Color grassLight = Color(0xFF43A047);
  static const Color cream = Color(0xFFF7F4E9); // 지면색
  static const Color ink = Color(0xFF1F2A20);
  static const Color inkSoft = Color(0xFF55645A);
  static const Color gold = Color(0xFFFFC93C);
  static const Color red = Color(0xFFD32F2F);
  static const Color orange = Color(0xFFF57C00);
  static const Color sky = Color(0xFF29B6F6);
  static const Color boardDark = Color(0xFF10241A); // 전광판
  static const Color boardGreen = Color(0xFF163B26);

  static const Color kakaoYellow = Color(0xFFFEE500);
  static const Color kakaoInk = Color(0xFF191919);
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: AppColors.grass,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.cream,
      fontFamily: 'Jua',
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: AppColors.ink,
        titleTextStyle: TextStyle(
          fontFamily: 'Jua',
          fontSize: 22,
          color: AppColors.ink,
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontFamily: 'Jua',
          fontSize: 40,
          height: 1.1,
          color: AppColors.ink,
        ),
        headlineMedium: TextStyle(
          fontFamily: 'Jua',
          fontSize: 30,
          height: 1.15,
          color: AppColors.ink,
        ),
        headlineSmall: TextStyle(
          fontFamily: 'Jua',
          fontSize: 24,
          height: 1.2,
          color: AppColors.ink,
        ),
        titleLarge: TextStyle(
          fontFamily: 'Jua',
          fontSize: 20,
          color: AppColors.ink,
        ),
        titleMedium: TextStyle(
          fontFamily: 'Jua',
          fontSize: 17,
          color: AppColors.ink,
        ),
        bodyLarge: TextStyle(
          fontFamily: 'Jua',
          fontSize: 16,
          height: 1.35,
          color: AppColors.ink,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Jua',
          fontSize: 14,
          height: 1.35,
          color: AppColors.ink,
        ),
        bodySmall: TextStyle(
          fontFamily: 'Jua',
          fontSize: 12,
          height: 1.3,
          color: AppColors.inkSoft,
        ),
        labelLarge: TextStyle(
          fontFamily: 'Jua',
          fontSize: 18,
          color: AppColors.ink,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          textStyle: const TextStyle(fontFamily: 'Jua', fontSize: 20),
          backgroundColor: AppColors.grass,
          foregroundColor: Colors.white,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          side: const BorderSide(color: AppColors.grass, width: 2),
          foregroundColor: AppColors.grassDark,
          textStyle: const TextStyle(fontFamily: 'Jua', fontSize: 18),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.grassDark,
          textStyle: const TextStyle(fontFamily: 'Jua', fontSize: 16),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.grass.withOpacity(0.35)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.grass.withOpacity(0.35)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.grass, width: 2),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.boardDark,
        contentTextStyle: const TextStyle(fontFamily: 'Jua', fontSize: 15, color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: AppColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.cream,
        showDragHandle: true,
      ),
    );
  }

  /// 숫자/타이머용 (Barlow Condensed)
  static const TextStyle numberStyle = TextStyle(
    fontFamily: 'BarlowCondensed',
    fontWeight: FontWeight.w700,
    letterSpacing: 0.5,
    color: AppColors.ink,
  );
}
