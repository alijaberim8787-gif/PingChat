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
    if (_userController.text.isEmpty || _passController.text.isEmpty) return _showError('لطفاً نام کاربری و رمز عبور را وارد کنید');
    if (!_isLogin && _nameController.text.isEmpty) return _showError('لطفاً نام نمایشی خود را وارد کنید');

    setState(() => _isLoading = true);
    try {
      Map<String, dynamic> user;
      if (_isLogin) {
        user = await ApiService.login(_userController.text.trim(), _passController.text.trim());
      } else {
        user = await ApiService.register(_userController.text.trim(), _passController.text.trim(), _nameController.text.trim());
      }
      if (mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => HomeScreen(user: user)), (route) => false);
    } catch (e) {
      if (mounted) _showError(e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // تابع نمایش خطا از بالای صفحه
  void _showError(String msg) {
    OverlayState overlayState = Overlay.of(context);
    OverlayEntry overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 10,
        left: 20, right: 20,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.redAccent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10)],
            ),
            child: Text(msg, style: const TextStyle(color: Colors.white, fontFamily: 'Vazirmatn', fontSize: 14), textAlign: TextAlign.center),
          ).animate().slideY(begin: -1, end: 0, curve: Curves.easeOutBack),
        ),
      ),
    );
    overlayState.insert(overlayEntry);
    Future.delayed(const Duration(seconds: 3), () => overlayEntry.remove());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned(top: -100, right: -100, child: Container(width: 300, height: 300, decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary.withOpacity(0.15)))),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: Column(
                children: [
                  const Icon(Icons.chat_bubble_rounded, size: 70, color: AppColors.primary).animate().scale(curve: Curves.easeOutBack),
                  const SizedBox(height: 20),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(color: AppColors.surface.withOpacity(0.5), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withOpacity(0.1))),
                        child: Column(
                          children: [
                            Container(
                              height: 50,
                              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(16)),
                              child: Row(
                                children: [
                                  Expanded(child: GestureDetector(onTap: () => setState(() => _isLogin = true), child: AnimatedContainer(duration: const Duration(milliseconds: 300), margin: const EdgeInsets.all(4), decoration: BoxDecoration(color: _isLogin ? AppColors.primary : Colors.transparent, borderRadius: BorderRadius.circular(12)), child: Center(child: Text('ورود', style: TextStyle(color: _isLogin ? Colors.white : Colors.grey, fontWeight: FontWeight.bold)))))),
                                  Expanded(child: GestureDetector(onTap: () => setState(() => _isLogin = false), child: AnimatedContainer(duration: const Duration(milliseconds: 300), margin: const EdgeInsets.all(4), decoration: BoxDecoration(color: !_isLogin ? AppColors.primary : Colors.transparent, borderRadius: BorderRadius.circular(12)), child: Center(child: Text('ثبت نام', style: TextStyle(color: !_isLogin ? Colors.white : Colors.grey, fontWeight: FontWeight.bold)))))),
                                ],
                              ),
                            ),
                            const SizedBox(height: 30),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 300),
                              child: Column(
                                children: [
                                  if (!_isLogin) ...[_buildTextField(_nameController, 'نام نمایشی (مثلا: علی)', Icons.badge_outlined), const SizedBox(height: 16)],
                                  _buildTextField(_userController, 'نام کاربری (یوزرنیم انگلیسی)', Icons.person_outline),
                                  const SizedBox(height: 16),
                                  _buildTextField(_passController, 'رمز عبور', Icons.lock_outline, isPass: true),
                                ],
                              ),
                            ),
                            const SizedBox(height: 30),
                            SizedBox(
                              width: double.infinity, height: 55,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _submit,
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                                child: Ink(decoration: BoxDecoration(gradient: const LinearGradient(colors: [AppColors.primary, AppColors.secondary]), borderRadius: BorderRadius.circular(16)), child: Center(child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : Text(_isLogin ? 'ورود به حساب' : 'ساخت حساب جدید', style: const TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)))),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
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
      controller: controller, obscureText: isPass, style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(hintText: hint, hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 14), prefixIcon: Icon(icon, color: AppColors.primary), filled: true, fillColor: AppColors.background.withOpacity(0.5), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.primary, width: 1.5))),
    );
  }
}
