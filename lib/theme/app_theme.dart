import 'dart:ui';
import 'package:flutter/material.dart';

class AppColors {
  static const Color canvas = Color(0xFFF8FAFC);
  static const Color surface = Colors.white;
  static const Color surfaceMuted = Color(0xFFF1F5F9);
  static const Color border = Color(0xFFE2E8F0);

  static const Color inkPrimary = Color(0xFF0F172A);
  static const Color inkSecondary = Color(0xFF475569);
  static const Color inkMuted = Color(0xFF94A3B8);

  static const Color brandNavy = Color(0xFF1E293B);
  static const Color brandTeal = Color(0xFF0F766E);

  static const Color saleEmerald = Color(0xFF059669);
  static const Color saleEmeraldSoft = Color(0xFFECFDF5);
  static const Color saleEmeraldBorder = Color(0xFFA7F3D0);

  static const Color purchaseBlue = Color(0xFF2563EB);
  static const Color purchaseBlueSoft = Color(0xFFEFF6FF);
  static const Color purchaseBlueBorder = Color(0xFFBFDBFE);

  static const Color warningAmber = Color(0xFFD97706);
  static const Color warningAmberSoft = Color(0xFFFFFBEB);
  static const Color warningAmberBorder = Color(0xFFFDE68A);

  static const Color dangerRose = Color(0xFFE11D48);
  static const Color dangerRoseSoft = Color(0xFFFFF1F2);
  static const Color dangerRoseBorder = Color(0xFFFECDD3);
}

class AppTextStyles {
  static const TextStyle pageTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.inkPrimary,
  );

  static const TextStyle heroAmount = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    color: AppColors.inkPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle sectionHeader = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.inkSecondary,
    letterSpacing: 0.8,
  );

  static const TextStyle cardTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.inkPrimary,
  );

  static const TextStyle cardSubtitle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.inkSecondary,
  );

  static const TextStyle tabularValue = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.inkPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle badgeLabel = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

class AppDimens {
  static const double screenPaddingH = 16.0;
  static const double screenPaddingV = 12.0;
  static const double cardRadius = 14.0;
  static const double inputRadius = 12.0;
  static const double pillRadius = 8.0;
  static const double sectionGap = 16.0;
  static const double itemGap = 10.0;
  static const double buttonHeight = 48.0;
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.brandTeal,
        primary: AppColors.brandTeal,
        surface: AppColors.surface,
      ),
      scaffoldBackgroundColor: AppColors.canvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.canvas,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: AppColors.inkPrimary, size: 22),
        titleTextStyle: AppTextStyles.pageTitle,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimens.cardRadius),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.canvas,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.inputRadius),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.inputRadius),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.inputRadius),
          borderSide: const BorderSide(color: AppColors.purchaseBlue, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.inputRadius),
          borderSide: const BorderSide(color: AppColors.dangerRose, width: 1.5),
        ),
        labelStyle: const TextStyle(fontSize: 13, color: AppColors.inkSecondary),
        hintStyle: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppColors.brandTeal,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, AppDimens.buttonHeight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.inputRadius),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, AppDimens.buttonHeight),
          side: const BorderSide(color: AppColors.brandTeal),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.inputRadius),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        elevation: 0,
        indicatorColor: AppColors.purchaseBlueSoft,
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.inkPrimary),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: AppTextStyles.heroAmount,
        titleLarge: AppTextStyles.pageTitle,
        titleMedium: AppTextStyles.cardTitle,
        bodyLarge: AppTextStyles.tabularValue,
        bodyMedium: AppTextStyles.cardSubtitle,
      ),
    );
  }
}
