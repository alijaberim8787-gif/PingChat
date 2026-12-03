import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/constants/app_colors.dart';
import '../../services/api_service.dart';
import '../home_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true; 
  bool _isLoading = false;

  final _nameController = TextEditingController();
  final _userController = TextEditingController();
  final _passController = TextEditingController();

  void _submit() async {
    FocusScope.of(context).unfocus();
    if (_userController.text.isEmpty || _passController.text.isEmpty) {
      _showError('لطفاً نام کاربری و رمز عبور را وارد کنید');
      return;
    }
    if (!_isLogin && _nameController.text.isEmpty) {
      _showError('لطفاً نام نمایشی خود را وارد کنید');
      return;
    }

    setState(() => _isLoading = true);

    try {
      Map<String, dynamic> user;
      if (_isLogin) {
        user = await ApiService.login(_userController.text.trim(), _passController.text.trim());
      } else {
        user = await ApiService.register(
          _userController.text.trim(), 
          _passController.text.trim(), 
          _nameController.text.trim()
        );
      }

      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context, 
          MaterialPageRoute(builder: (_) => HomeScreen(user: user)), 
          (route) => false
        );
      }
    } catch (e) {
      if (mounted) _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontFamily: 'Vazirmatn')),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      )
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // هاله‌های نورانی پس‌زمینه (با انیمیشن استاندارد فلاتر برای جلوگیری از خطا)
          Positioned(
            top: -100, right: -100,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1.0, end: 1.2),
              duration: const Duration(seconds: 3),
              curve: Curves.easeInOut,
              builder: (context, value, child) {
                return Transform.scale(
                  scale: value,
                  child: Container(
                    width: 300, height: 300,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary.withOpacity(0.2)),
                  ),
                );
              },
            ),
          ),
          Positioned(
            bottom: -50, left: -100,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1.0, end: 1.2),
              duration: const Duration(seconds: 4),
              curve: Curves.easeInOut,
              builder: (context, value, child) {
                return Transform.scale(
                  scale: value,
                  child: Container(
                    width: 250, height: 250,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.secondary.withOpacity(0.15)),
                  ),
                );
              },
            ),
          ),
          
          // بدنه اصلی
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // لوگو
                  const Icon(Icons.chat_bubble_rounded, size: 80, color: AppColors.primary)
                      .animate().scale(duration: 600.ms, curve: Curves.easeOutBack).fadeIn(),
                  const SizedBox(height: 10),
                  const Text('Ping Chat', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white))
                      .animate().slideY(begin: 0.5).fadeIn(delay: 200.ms),
                  
                  const SizedBox(height: 40),

                  // کارت شیشه‌ای (Glassmorphism)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppColors.surface.withOpacity(0.4),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.white.withOpacity(0.1)),
                        ),
                        child: Column(
                          children: [
                            // دکمه‌های تغییر حالت (ورود / ثبت نام)
                            Container(
                              height: 50,
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => setState(() => _isLogin = true),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 300),
                                        margin: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: _isLogin ? AppColors.primary : Colors.transparent,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Center(child: Text('ورود', style: TextStyle(color: _isLogin ? Colors.white : Colors.grey, fontWeight: FontWeight.bold))),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => setState(() => _isLogin = false),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 300),
                                        margin: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: !_isLogin ? AppColors.primary : Colors.transparent,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Center(child: Text('ثبت نام', style: TextStyle(color: !_isLogin ? Colors.white : Colors.grey, fontWeight: FontWeight.bold))),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 30),

                            // فیلدهای ورودی
                            AnimatedSize(
                              duration: const Duration(milliseconds: 300),
                              child: Column(
                                children: [
                                  if (!_isLogin) ...[
                                    _buildTextField(_nameController, 'نام نمایشی (مثلا: علی)', Icons.badge_outlined),
                                    const SizedBox(height: 16),
                                  ],
                                  _buildTextField(_userController, 'نام کاربری (یوزرنیم انگلیسی)', Icons.person_outline),
                                  const SizedBox(height: 16),
                                  _buildTextField(_passController, 'رمز عبور', Icons.lock_outline, isPass: true),
                                ],
                              ),
                            ),
                            
                            const SizedBox(height: 30),

                            // دکمه ثبت / ورود با گرادیان
                            SizedBox(
                              width: double.infinity,
                              height: 55,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                child: Ink(
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(colors: [AppColors.primary, AppColors.secondary]),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Center(
                                    child: _isLoading 
                                        ? const CircularProgressIndicator(color: Colors.white)
                                        : Text(_isLogin ? 'ورود به حساب' : 'ساخت حساب جدید', style: const TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ).animate().slideY(begin: 0.2, duration: 500.ms, delay: 300.ms).fadeIn(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint, IconData icon, {bool isPass = false}) {
    return TextField(
      controller: controller,
      obscureText: isPass,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
        prefixIcon: Icon(icon, color: AppColors.primary),
        filled: true,
        fillColor: AppColors.background.withOpacity(0.5),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
      ),
    );
  }
}
