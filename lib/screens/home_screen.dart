import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      appBar: AppBar(
        title: const Text('پینگ چت', style: TextStyle(fontFamily: 'Vazirmatn')),
        backgroundColor: AppColors.darkSurface,
        foregroundColor: Colors.white,
      ),
      body: const Center(
        child: Text(
          'لیست چت‌ها اینجا نمایش داده می‌شود',
          style: TextStyle(color: Colors.white70, fontFamily: 'Vazirmatn'),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {},
        backgroundColor: AppColors.primaryPurple,
        child: const Icon(Icons.add_comment, color: Colors.white),
      ),
    );
  }
}
