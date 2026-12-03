import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../main.dart'; // برای دسترسی به ThemeProvider
import '../core/constants/app_colors.dart';
import 'chat_screen.dart';
import 'auth/auth_screen.dart';
import '../services/api_service.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  // دیالوگ برای شروع چت جدید (گرفتن آیدی کاربر مقابل)
  void _showStartChatDialog() {
    final TextEditingController idController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('شروع چت جدید', style: TextStyle(color: Colors.white)),
          content: TextField(
            controller: idController,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'آیدی عددی کاربر را وارد کنید',
              hintStyle: const TextStyle(color: Colors.grey),
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('لغو', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                final id = int.tryParse(idController.text.trim());
                if (id != null) {
                  Navigator.pop(context);
                  // رفتن به صفحه چت با آیدی وارد شده
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      currentUser: widget.user,
                      contactId: id,
                      contactName: 'کاربر $id',
                    )
                  ));
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('شروع چت', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          'پینگ چت',
          style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.bold, fontSize: 24),
        ).animate().fadeIn().slideX(),
        actions: [
          // دکمه تغییر تم
          IconButton(
            icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: theme.colorScheme.onSurface),
            onPressed: () => Provider.of<ThemeProvider>(context, listen: false).toggleTheme(),
          ).animate().scale(delay: 200.ms),
          // دکمه خروج
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            onPressed: () async {
              await ApiService.logout();
              if (mounted) {
                Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const AuthScreen()), (route) => false);
              }
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildEmptyState('هنوز چتی ندارید', 'برای شروع، روی دکمه + کلیک کنید', Icons.chat_bubble_outline_rounded),
          _buildEmptyState('هنوز تماسی ندارید', 'تاریخچه تماس‌های شما اینجا نمایش داده می‌شود', Icons.call_outlined),
          _buildEmptyState('هنوز گروهی ندارید', 'گروه‌های خود را بسازید و با دوستانتان در ارتباط باشید', Icons.group_outlined),
          _buildProfile(theme, isDark),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: theme.colorScheme.surface,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: Colors.grey,
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_rounded), label: 'چت‌ها'),
          BottomNavigationBarItem(icon: Icon(Icons.call_rounded), label: 'تماس‌ها'),
          BottomNavigationBarItem(icon: Icon(Icons.group_rounded), label: 'گروه‌ها'),
          BottomNavigationBarItem(icon: Icon(Icons.person_rounded), label: 'پروفایل'),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showStartChatDialog,
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add_comment_rounded, color: Colors.white),
      ).animate().scale(delay: 500.ms, curve: Curves.easeOutBack),
    );
  }

  // طراحی حالت خالی (Empty State) با انیمیشن
  Widget _buildEmptyState(String title, String subtitle, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 100, color: Colors.grey.withOpacity(0.3))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scale(begin: const Offset(0.9, 0.9), end: const Offset(1.1, 1.1), duration: 2.seconds),
          const SizedBox(height: 24),
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 20, fontWeight: FontWeight.bold)).animate().fadeIn(delay: 200.ms),
          const SizedBox(height: 8),
          Text(subtitle, style: const TextStyle(color: Colors.grey, fontSize: 14)).animate().fadeIn(delay: 400.ms),
        ],
      ),
    );
  }

  // بخش پروفایل کاربر
  Widget _buildProfile(ThemeData theme, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 20),
          CircleAvatar(
            radius: 60,
            backgroundColor: AppColors.primary.withOpacity(0.2),
            child: const Icon(Icons.person, size: 70, color: AppColors.primary),
          ).animate().scale(curve: Curves.easeOutBack),
          const SizedBox(height: 20),
          Text(
            widget.user['displayName'] ?? 'کاربر پینگ',
            style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 26, fontWeight: FontWeight.bold),
          ).animate().fadeIn(),
          Text(
            '@${widget.user['username']}',
            style: const TextStyle(color: Colors.grey, fontSize: 16),
          ).animate().fadeIn(delay: 200.ms),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.secondary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.secondary.withOpacity(0.3)),
            ),
            child: Text(
              'ID: ${widget.user['pingId']}',
              style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ).animate().slideY(begin: 0.5, delay: 400.ms),
        ],
      ),
    );
  }
}