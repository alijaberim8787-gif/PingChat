import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.lightBackground,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primaryPurple,
        secondary: AppColors.secondaryBlue,
        surface: AppColors.lightSurface,
        onSurface: AppColors.lightTextPrimary,
      ),
      fontFamily: 'Vazirmatn',
      useMaterial3: true,
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primaryPurple,
        secondary: AppColors.secondaryBlue,
        surface: AppColors.darkSurface,
        onSurface: AppColors.darkTextPrimary,
      ),
      fontFamily: 'Vazirmatn',
      useMaterial3: true,
    );
  }
}
