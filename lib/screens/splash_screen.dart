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
  @override
  void initState() {
    super.initState();
    _checkLogin();
  }

  Future<void> _checkLogin() async {
    await Future.delayed(const Duration(milliseconds: 2500));
    if (!mounted) return;

    final user = await ApiService.getSavedUser();
    if (user != null) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeScreen(user: user)));
    } else {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
    }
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
              width: 130, height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.8), blurRadius: 100, spreadRadius: 30)],
              ),
              child: const Icon(Icons.chat_bubble_rounded, size: 90, color: Colors.white),
            ).animate(onPlay: (controller) => controller.repeat(reverse: true))
             .scale(begin: const Offset(0.9, 0.9), end: const Offset(1.1, 1.1), duration: 1.5.seconds, curve: Curves.easeInOut)
             .fadeIn(),
            
            const SizedBox(height: 40),
            
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(colors: [AppColors.primary, AppColors.secondary]).createShader(bounds),
              child: const Text('Ping Chat', style: TextStyle(fontSize: 45, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2.0)),
            ).animate().slideY(begin: 0.5, duration: 800.ms, curve: Curves.easeOutBack).fadeIn(),
            
            const SizedBox(height: 10),
            
            Text('ارتباطی فراتر از پیام‌ها', style: TextStyle(fontSize: 16, color: AppColors.textSecondary, letterSpacing: 1.2)).animate().fadeIn(delay: 500.ms),
          ],
        ),
      ),
    );
  }
}