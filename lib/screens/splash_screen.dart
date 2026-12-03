
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/constants/app_colors.dart';
import '../services/api_service.dart';
import 'auth/auth_screen.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    _navigate();
  }

  Future<void> _navigate() async {
    if (_isNavigating) return;
    _isNavigating = true;

    // نمایش حداقل زمان انیمیشن شروع
    await Future.delayed(
      const Duration(milliseconds: 1800),
    );

    if (!mounted) return;

    Widget nextScreen = const AuthScreen();

    try {
      final user = await ApiService.getSavedUser();

      if (user != null && user['id'] != null) {
        nextScreen = HomeScreen(user: user);
      }
    } catch (_) {
      nextScreen = const AuthScreen();
    }

    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (
          context,
          animation,
          secondaryAnimation,
        ) {
          return nextScreen;
        },
        transitionsBuilder: (
          context,
          animation,
          secondaryAnimation,
          child,
        ) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        transitionDuration:
            const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.6),
                    blurRadius: 80,
                    spreadRadius: 20,
                  ),
                ],
              ),
              child: const Icon(
                Icons.chat_bubble_rounded,
                size: 90,
                color: Colors.white,
              ),
            ).animate(
              onPlay: (controller) {
                controller.repeat(reverse: true);
              },
            ).scale(
              begin: const Offset(0.9, 0.9),
              end: const Offset(1.1, 1.1),
              duration: 1.5.seconds,
            ),

            const SizedBox(height: 40),

            ShaderMask(
              shaderCallback: (bounds) {
                return const LinearGradient(
                  colors: [
                    AppColors.primary,
                    AppColors.secondary,
                  ],
                ).createShader(bounds);
              },
              child: const Text(
                'Ping Chat',
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
            ).animate().fadeIn(),

            const SizedBox(height: 10),

            Text(
              'ارتباطی فراتر از پیام‌ها',
              style: TextStyle(
                fontSize: 16,
                color: AppColors.textSecondary.withOpacity(0.7),
              ),
            ).animate().fadeIn(
                  delay: 500.ms,
                ),

            const SizedBox(height: 45),

            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
