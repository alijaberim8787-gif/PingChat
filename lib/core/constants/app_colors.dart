import 'package:flutter/material.dart';

class AppColors {
  // رنگ‌های اصلی برند (نئون)
  static const Color primary = Color(0xFF8A2BE2); // بنفش الکتریکی
  static const Color secondary = Color(0xFF00E5FF); // آبی نئونی
  
  // رنگ‌های تم تاریک (Dark Mode)
  static const Color background = Color(0xFF090A0F); // سرمه‌ای بسیار تیره
  static const Color surface = Color(0xFF1A1B26); // کارت‌های تیره
  static const Color textPrimary = Colors.white;
  static const Color textSecondary = Color(0xFF8B8D98); // خاکستری مایل به آبی

  // رنگ‌های تم روشن (Light Mode)
  static const Color lightBackground = Color(0xFFF5F6FA);
  static const Color lightSurface = Colors.white;
  static const Color lightTextPrimary = Color(0xFF1A1B26);
  static const Color lightTextSecondary = Color(0xFF666666);

  // گرادیان‌های آماده برای دکمه‌ها و حباب پیام‌ها
  static const LinearGradient neonGradient = LinearGradient(
    colors: [primary, secondary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}