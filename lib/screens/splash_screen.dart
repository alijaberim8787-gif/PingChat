import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/constants/app_colors.dart';
import 'auth/login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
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
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: AppColors.primary.withOpacity(0.5), blurRadius: 80, spreadRadius: 20),
                ],
              ),
              child: const Icon(Icons.chat_bubble_rounded, size: 100, color: AppColors.primary),
            ).animate().scale(duration: 800.ms, curve: Curves.easeOutBack).fadeIn(),
            const SizedBox(height: 30),
            const Text('Ping Chat', style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: Colors.white)).animate().slideY(begin: 0.5, duration: 600.ms, delay: 200.ms).fadeIn(),
            const SizedBox(height: 10),
            Text('با پینگ چت، همیشه در ارتباط باشید', style: TextStyle(fontSize: 16, color: AppColors.textSecondary)).animate().fadeIn(delay: 400.ms),
          ],
        ),
      ),
    );
  }
}
