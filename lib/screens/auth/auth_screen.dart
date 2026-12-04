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

  @override
  void dispose() {
    _nameController.dispose(); _userController.dispose(); _passController.dispose();
    super.dispose();
  }

  void _submit() async {
    FocusScope.of(context).unfocus();
    if (_userController.text.trim().isEmpty || _passController.text.isEmpty) return _showError('لطفاً نام کاربری و رمز عبور را وارد کنید');
    if (!_isLogin && _nameController.text.trim().isEmpty) return _showError('لطفاً نام نمایشی خود را وارد کنید');

    setState(() => _isLoading = true);
    try {
      Map<String, dynamic> user = _isLogin 
        ? await ApiService.login(_userController.text.trim(), _passController.text)
        : await ApiService.register(_userController.text.trim(), _passController.text, _nameController.text.trim());
      
      if (mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => HomeScreen(user: user)), (route) => false);
    } catch (e) {
      if (mounted) _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg), 
      backgroundColor: Colors.redAccent, 
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // هاله‌های نورانی پس‌زمینه
          Positioned(top: -50, right: -50, child: _buildGlowCircle(200, AppColors.primary)),
          Positioned(bottom: -50, left: -50, child: _buildGlowCircle(200, AppColors.secondary)),
          
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // آیکون بالای صفحه
                  const Icon(Icons.chat_bubble_rounded, size: 70, color: AppColors.primary)
                      .animate().scale(curve: Curves.easeOutBack, duration: 600.ms).fadeIn(),
                  const SizedBox(height: 20),
                  
                  // کارت شیشه‌ای (Glassmorphism)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: Colors.white.withOpacity(0.1), width: 1.5),
                        ),
                        child: Column(
                          children: [
                            // سوییچ ورود / ثبت نام
                            Container(
                              height: 55,
                              decoration: BoxDecoration(
                                color: AppColors.background.withOpacity(0.5),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  _buildTab('ورود', _isLogin, () => setState(() => _isLogin = true)),
                                  _buildTab('ثبت نام', !_isLogin, () => setState(() => _isLogin = false)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 30),

                            // فیلدها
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

                            // دکمه Liquid Drop (قطره آب)
                            _isLoading 
                              ? const CircularProgressIndicator(color: AppColors.primary)
                              : LiquidButton(
                                  text: _isLogin ? 'ورود به حساب' : 'ساخت حساب جدید',
                                  onTap: _submit,
                                ),
                          ],
                        ),
                      ),
                    ),
                  ).animate().slideY(begin: 0.2, duration: 500.ms, delay: 200.ms).fadeIn(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlowCircle(double size, Color color) {
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color.withOpacity(0.15)),
    ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(begin: const Offset(1, 1), end: const Offset(1.3, 1.3), duration: 4.seconds);
  }

  Widget _buildTab(String text, bool isActive, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            gradient: isActive ? AppColors.neonGradient : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(text, style: TextStyle(
              color: isActive ? Colors.white : Colors.grey, 
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            )),
          ),
        ),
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
        hintStyle: const TextStyle(color: Colors.grey, fontSize: 14), 
        prefixIcon: Icon(icon, color: AppColors.primary), 
        filled: true, 
        fillColor: AppColors.background.withOpacity(0.5), 
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none), 
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
      ),
    );
  }
}

// ==========================================
// ویجت اختصاصی دکمه با افکت قطره آب (Liquid Drop)
// ==========================================
class LiquidButton extends StatefulWidget {
  final String text;
  final VoidCallback onTap;

  const LiquidButton({super.key, required this.text, required this.onTap});

  @override
  State<LiquidButton> createState() => _LiquidButtonState();
}

class _LiquidButtonState extends State<LiquidButton> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  Offset _tapPosition = Offset.zero;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _scaleAnimation = Tween<double>(begin: 0.0, end: 3.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    setState(() {
      _tapPosition = details.localPosition;
      _isPressed = true;
    });
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _handleTapDown,
      onTapUp: (_) {
        setState(() => _isPressed = false);
        Future.delayed(const Duration(milliseconds: 150), widget.onTap);
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: Container(
          width: double.infinity,
          height: 60,
          decoration: BoxDecoration(
            gradient: AppColors.neonGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(color: AppColors.primary.withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 5)),
              BoxShadow(color: AppColors.secondary.withOpacity(0.2), blurRadius: 30, offset: const Offset(0, 10)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                // افکت قطره آب (Ripple)
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Positioned(
                      left: _tapPosition.dx - 50,
                      top: _tapPosition.dy - 50,
                      child: Transform.scale(
                        scale: _scaleAnimation.value,
                        child: Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.3 * (1 - _controller.value)),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                // متن دکمه
                Center(
                  child: Text(
                    widget.text,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 1.0),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}