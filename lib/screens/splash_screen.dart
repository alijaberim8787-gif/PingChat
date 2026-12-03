import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/constants/app_colors.dart';
import 'auth/auth_screen.dart'; // ایمپورت صفحه جدید لاگین/ثبت نام

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    // هدایت خودکار به صفحه لاگین پس از 3 ثانیه
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => const AuthScreen(),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return FadeTransition(opacity: animation, child: child);
            },
            transitionDuration: const Duration(milliseconds: 800),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // لوگو با هاله نورانی
            Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.6), 
                    blurRadius: 80, 
                    spreadRadius: 20
                  ),
                ],
              ),
              child: const Icon(
                Icons.chat_bubble_rounded, 
                size: 90, 
                color: Colors.white
              ),
            ).animate().scale(duration: 1.seconds, curve: Curves.easeOutBack).fadeIn(),
            
            const SizedBox(height: 30),
            
            // نام اپلیکیشن
            const Text(
              'Ping Chat',
              style: TextStyle(
                fontSize: 38, 
                fontWeight: FontWeight.bold, 
                color: Colors.white,
                letterSpacing: 1.5,
              ),
            ).animate().slideY(begin: 0.5, duration: 800.ms, delay: 200.ms).fadeIn(),
            
            const SizedBox(height: 10),
            
            // شعار
            Text(
              'ارتباطی فراتر از پیام‌ها',
              style: TextStyle(
                fontSize: 16, 
                color: AppColors.textSecondary.withOpacity(0.8),
                letterSpacing: 1.0,
              ),
            ).animate().fadeIn(delay: 500.ms),
          ],
        ),
      ),
    );
  }
}