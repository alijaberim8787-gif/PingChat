import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart';
import '../core/constants/app_colors.dart';
import '../services/api_service.dart';
import 'chat_screen.dart';
import 'auth/auth_screen.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  const HomeScreen({super.key, required this.user});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  List<dynamic> _chats = [];
  bool _isLoadingChats = true;
  
  // تنظیمات
  bool _notificationsEnabled = true;
  bool _vibrationEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _loadChats();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notificationsEnabled = prefs.getBool('notifications') ?? true;
      _vibrationEnabled = prefs.getBool('vibration') ?? true;
    });
  }

  Future<void> _saveSetting(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  Future<void> _loadChats() async {
    try {
      final chats = await ApiService.getConversations(int.parse(widget.user['id'].toString()));
      if (!mounted) return;
      setState(() { _chats = chats; _isLoadingChats = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingChats = false);
      _showSnack(e.toString());
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg), 
      behavior: SnackBarBehavior.floating, 
      backgroundColor: AppColors.surface,
    ));
  }

  void _openSavedMessages() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatScreen(currentUser: widget.user, contactId: int.tryParse(widget.user['id'].toString()) ?? 0, contactName: 'پیام‌های ذخیره شده')),
    ).then((_) => _loadChats());
  }

  void _showStartChatDialog() {
    final idController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('جستجوی کاربر', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: idController, 
          keyboardType: TextInputType.number, 
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'آیدی ۶ رقمی را وارد کنید', 
            hintStyle: const TextStyle(color: Colors.grey), 
            filled: true, 
            fillColor: AppColors.background, 
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () { idController.dispose(); Navigator.pop(dialogContext); }, 
            child: const Text('لغو', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              final id = idController.text.trim();
              if (id.isEmpty) return;
              Navigator.pop(dialogContext);
              
              try {
                final user = await ApiService.searchUser(id);
                if (!mounted) return;
                if (user != null) {
                  final parsedId = int.tryParse(user['id'].toString()) ?? 0;
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => ChatScreen(currentUser: widget.user, contactId: parsedId, contactName: user['name'] ?? 'کاربر')
                  )).then((_) => _loadChats());
                } else {
                  _showSnack('کاربری با این آیدی یافت نشد');
                }
              } catch (e) {
                if (mounted) _showSnack(e.toString());
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            child: const Text('جستجو', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: _currentIndex == 0 ? AppBar(
        backgroundColor: Colors.transparent, 
        elevation: 0,
        title: ShaderMask(
          shaderCallback: (bounds) => AppColors.neonGradient.createShader(bounds),
          child: const Text('پینگ چت', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26)),
        ),
        actions: [
          IconButton(
            icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: theme.colorScheme.onSurface), 
            onPressed: () => Provider.of<ThemeProvider>(context, listen: false).toggleTheme(),
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.redAccent), 
            onPressed: () async { 
              await ApiService.logout(); 
              if (mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const AuthScreen()), (route) => false); 
            }
          ),
        ],
      ) : null,
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildChatsList(theme),
          _buildSettings(theme),
          _buildProfile(theme),
        ],
      ),
      // نوار پایین شیشه‌ای (Glassmorphism)
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.all(16),
          height: 70,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildNavItem(0, Icons.chat_bubble_rounded, 'چت‌ها'),
                    _buildNavItem(1, Icons.settings_rounded, 'تنظیمات'),
                    _buildNavItem(2, Icons.person_rounded, 'پروفایل'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: _currentIndex == 0 ? FloatingActionButton(
        onPressed: _showStartChatDialog, 
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          width: 60, height: 60,
          decoration: BoxDecoration(
            gradient: AppColors.neonGradient,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.5), blurRadius: 20, offset: const Offset(0, 5))],
          ),
          child: const Icon(Icons.add_comment_rounded, color: Colors.white, size: 28),
        ),
      ).animate().scale(curve: Curves.easeOutBack) : null,
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () { 
        if (index == 0) _loadChats(); 
        setState(() => _currentIndex = index); 
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary.withOpacity(0.2) : Colors.transparent, 
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isSelected ? AppColors.secondary : Colors.grey, size: 26).animate(target: isSelected ? 1 : 0).scale(begin: const Offset(1,1), end: const Offset(1.2, 1.2)),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: isSelected ? AppColors.secondary : Colors.grey, fontSize: 11, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
          ],
        ),
      ),
    );
  }

  Widget _buildChatsList(ThemeData theme) {
    if (_isLoadingChats) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadChats,
      child: ListView(
        padding: const EdgeInsets.only(top: 10, bottom: 100), // فاصله برای FAB
        children: [
          // دکمه پیام‌های ذخیره شده
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            leading: Container(
              width: 55, height: 55,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.neonGradient),
              child: const Icon(Icons.bookmark, color: Colors.white),
            ),
            title: Text('پیام‌های ذخیره شده', style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.bold, fontSize: 16)),
            subtitle: const Text('یادداشت‌های شخصی شما', style: TextStyle(color: Colors.grey, fontSize: 13)),
            onTap: _openSavedMessages,
          ).animate().fadeIn().slideX(begin: 0.1),
          
          const Divider(color: Colors.grey, height: 30, indent: 20, endIndent: 20),
          
          if (_chats.isEmpty) 
            Center(
              child: Padding(
                padding: const EdgeInsets.all(40), 
                child: Column(
                  children: [
                    const Icon(Icons.chat_bubble_outline, size: 80, color: Colors.grey),
                    const SizedBox(height: 16),
                    const Text('هنوز چتی ندارید', style: TextStyle(color: Colors.grey, fontSize: 18)),
                  ],
                ),
              ),
            )
          else
            ..._chats.asMap().entries.map((entry) {
              int index = entry.key;
              var chat = entry.value;
              final id = int.tryParse(chat['id'].toString());
              if (id == null) return const SizedBox.shrink();
              
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                leading: CircleAvatar(
                  radius: 28, 
                  backgroundColor: AppColors.surface, 
                  child: const Icon(Icons.person, color: AppColors.primary, size: 30),
                ),
                title: Text(chat['name'] ?? 'کاربر', style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.bold, fontSize: 16)),
                subtitle: Text(chat['lastMessage'] ?? '', style: const TextStyle(color: Colors.grey, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(chat['time'] ?? '', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                    const SizedBox(height: 6),
                    const Icon(Icons.done_all, color: AppColors.primary, size: 16),
                  ],
                ),
                onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => ChatScreen(currentUser: widget.user, contactId: id, contactName: chat['name'] ?? 'کاربر')
                )).then((_) => _loadChats()),
              ).animate().fadeIn(delay: (index * 50).ms).slideX(begin: 0.1);
            }).toList(),
        ],
      ),
    );
  }

  Widget _buildProfile(ThemeData theme) {
    return SingleChildScrollView(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 60, bottom: 30),
            decoration: const BoxDecoration(
              gradient: AppColors.neonGradient,
              borderRadius: BorderRadius.only(bottomLeft: Radius.circular(40), bottomRight: Radius.circular(40)),
            ),
            child: Column(
              children: [
                const CircleAvatar(radius: 55, backgroundColor: Colors.white24, child: Icon(Icons.person, size: 70, color: Colors.white)),
                const SizedBox(height: 20),
                Text(widget.user['displayName'] ?? 'کاربر', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text('@${widget.user['username']}', style: const TextStyle(color: Colors.white70, fontSize: 16)),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(20)),
                  child: Text('ID: ${widget.user['pingId']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1)),
                ),
              ],
            ),
          ).animate().slideY(begin: -0.2),
          
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                _buildProfileMenuItem(Icons.edit, 'ویرایش پروفایل', () {}),
                _buildProfileMenuItem(Icons.lock_outline, 'تغییر رمز عبور', () {}),
                _buildProfileMenuItem(Icons.bookmark_outline, 'پیام‌های ذخیره شده', _openSavedMessages),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildProfileMenuItem(IconData icon, String title, VoidCallback onTap) {
    return Card(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Icon(icon, color: AppColors.primary, size: 28),
        title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 16)),
        trailing: const Icon(Icons.chevron_left, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }

  Widget _buildSettings(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 10),
        const Text('تنظیمات پیام‌ها', style: TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20)),
          child: Column(
            children: [
              SwitchListTile(
                value: _notificationsEnabled,
                activeColor: AppColors.primary,
                title: const Text('اعلان‌ها', style: TextStyle(color: Colors.white)),
                subtitle: const Text('نمایش اعلان پیام‌های جدید', style: TextStyle(color: Colors.grey, fontSize: 12)),
                onChanged: (v) { setState(() => _notificationsEnabled = v); _saveSetting('notifications', v); },
              ),
              const Divider(color: Colors.grey, height: 1),
              SwitchListTile(
                value: _vibrationEnabled,
                activeColor: AppColors.primary,
                title: const Text('لرزش', style: TextStyle(color: Colors.white)),
                subtitle: const Text('لرزش هنگام دریافت پیام', style: TextStyle(color: Colors.grey, fontSize: 12)),
                onChanged: (v) { setState(() => _vibrationEnabled = v); _saveSetting('vibration', v); },
              ),
            ],
          ),
        ),
        
        const SizedBox(height: 30),
        const Text('تنظیمات عمومی', style: TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20)),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.language, color: AppColors.primary),
                title: const Text('زبان برنامه', style: TextStyle(color: Colors.white)),
                subtitle: const Text('فارسی', style: TextStyle(color: Colors.grey, fontSize: 12)),
                trailing: const Icon(Icons.chevron_left, color: Colors.grey),
                onTap: () {},
              ),
              const Divider(color: Colors.grey, height: 1),
              ListTile(
                leading: const Icon(Icons.dark_mode, color: AppColors.primary),
                title: const Text('حالت تاریک', style: TextStyle(color: Colors.white)),
                trailing: Switch(
                  value: Provider.of<ThemeProvider>(context).isDarkMode,
                  activeColor: AppColors.primary,
                  onChanged: (v) => Provider.of<ThemeProvider>(context, listen: false).toggleTheme(),
                ),
                onTap: () => Provider.of<ThemeProvider>(context, listen: false).toggleTheme(),
              ),
            ],
          ),
        ),
        
        const SizedBox(height: 40),
        Center(
          child: TextButton.icon(
            onPressed: () async { 
              await ApiService.logout(); 
              if (mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const AuthScreen()), (route) => false); 
            },
            icon: const Icon(Icons.exit_to_app, color: Colors.red),
            label: const Text('خروج از حساب کاربری', style: TextStyle(color: Colors.red, fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        )
      ],
    );
  }
}