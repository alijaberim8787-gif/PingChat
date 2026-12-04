import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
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

  @override
  void initState() {
    super.initState();
    _loadChats();
  }

  Future<void> _loadChats() async {
    try {
      final chats = await ApiService.getConversations(int.parse(widget.user['id'].toString()));
      if (!mounted) return;
      setState(() { _chats = chats; _isLoadingChats = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingChats = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))));
    }
  }

  void _openSavedMessages() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatScreen(currentUser: widget.user, contactId: int.parse(widget.user['id'].toString()), contactName: 'پیام‌های ذخیره شده')),
    ).then((_) => _loadChats());
  }

  void _showStartChatDialog() {
    final TextEditingController idController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('جستجوی کاربر', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: idController, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(hintText: 'آیدی ۶ رقمی را وارد کنید', hintStyle: const TextStyle(color: Colors.grey), filled: true, fillColor: AppColors.background, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('لغو', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () async {
              final id = idController.text.trim();
              if (id.isNotEmpty) {
                Navigator.pop(context);
                try {
                  final user = await ApiService.searchUser(id);
                  if (user != null) {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(currentUser: widget.user, contactId: user['id'], contactName: user['name']))).then((_) => _loadChats());
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('کاربری با این آیدی یافت نشد')));
                  }
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))));
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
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
        backgroundColor: theme.scaffoldBackgroundColor, elevation: 0,
        title: Text('پینگ چت', style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.bold, fontSize: 24)),
        actions: [
          IconButton(icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode, color: theme.colorScheme.onSurface), onPressed: () => Provider.of<ThemeProvider>(context, listen: false).toggleTheme()),
          IconButton(icon: const Icon(Icons.logout, color: Colors.redAccent), onPressed: () async { await ApiService.logout(); if (mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const AuthScreen()), (route) => false); }),
        ],
      ) : null,
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildChatsList(theme, isDark),
          _buildSettings(theme),
          _buildProfile(theme),
        ],
      ),
      bottomNavigationBar: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            height: 70,
            decoration: BoxDecoration(color: theme.colorScheme.surface.withOpacity(0.8), border: Border(top: BorderSide(color: Colors.white.withOpacity(0.1)))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(0, Icons.chat_bubble_rounded, 'چت‌ها', theme),
                _buildNavItem(1, Icons.settings_rounded, 'تنظیمات', theme),
                _buildNavItem(2, Icons.person_rounded, 'پروفایل', theme),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: _currentIndex == 0 ? FloatingActionButton(
        onPressed: _showStartChatDialog, backgroundColor: AppColors.primary, child: const Icon(Icons.add_comment_rounded, color: Colors.white),
      ).animate().scale(curve: Curves.easeOutBack) : null,
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label, ThemeData theme) {
    final isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () { if (index == 0) _loadChats(); setState(() => _currentIndex = index); },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(color: isSelected ? AppColors.primary.withOpacity(0.1) : Colors.transparent, borderRadius: BorderRadius.circular(20)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isSelected ? AppColors.primary : Colors.grey, size: 26),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: isSelected ? AppColors.primary : Colors.grey, fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
          ],
        ),
      ),
    );
  }

  Widget _buildChatsList(ThemeData theme, bool isDark) {
    if (_isLoadingChats) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    
    final savedChat = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: const CircleAvatar(radius: 26, backgroundColor: AppColors.primary, child: Icon(Icons.bookmark, color: Colors.white)),
      title: Text('پیام‌های ذخیره شده', style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.bold)),
      subtitle: const Text('یادداشت‌های شخصی شما', style: TextStyle(color: Colors.grey)),
      onTap: _openSavedMessages,
    );

    return ListView(
      padding: const EdgeInsets.only(top: 10),
      children: [
        savedChat,
        const Divider(color: Colors.grey, height: 1),
        if (_chats.isEmpty) 
          const Center(child: Padding(padding: EdgeInsets.all(40), child: Text('هنوز چتی ندارید', style: TextStyle(color: Colors.grey))))
        else
          ..._chats.map((chat) {
            final id = int.tryParse(chat['id'].toString());
            if (id == null) return const SizedBox.shrink();
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: CircleAvatar(radius: 26, backgroundColor: AppColors.surface, child: const Icon(Icons.person, color: AppColors.primary)),
              title: Text(chat['name'] ?? 'کاربر', style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.bold)),
              subtitle: Text(chat['lastMessage'] ?? '', style: const TextStyle(color: Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: Text(chat['time'] ?? '', style: const TextStyle(color: Colors.grey, fontSize: 12)),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(currentUser: widget.user, contactId: id, contactName: chat['name'] ?? 'کاربر'))).then((_) => _loadChats()),
            );
          }).toList(),
      ],
    );
  }

  Widget _buildProfile(ThemeData theme) {
    return SingleChildScrollView(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 60, bottom: 30),
            decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.primary, AppColors.secondary], begin: Alignment.topLeft, end: Alignment.bottomRight)),
            child: Column(
              children: [
                const CircleAvatar(radius: 50, backgroundColor: Colors.white24, child: Icon(Icons.person, size: 60, color: Colors.white)),
                const SizedBox(height: 16),
                Text(widget.user['displayName'] ?? 'کاربر', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('@${widget.user['username']}', style: const TextStyle(color: Colors.white70, fontSize: 16)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(20)),
                  child: Text('ID: ${widget.user['pingId']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildProfileMenuItem(Icons.edit, 'ویرایش پروفایل', () {}),
                _buildProfileMenuItem(Icons.lock, 'تغییر رمز عبور', () {}),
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
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        trailing: const Icon(Icons.chevron_left, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }

  Widget _buildSettings(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('تنظیمات حساب', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        _buildSettingItem(Icons.person, 'اطلاعات حساب', 'نام، شماره و بیوگرافی'),
        _buildSettingItem(Icons.security, 'حریم خصوصی', 'آخرین بازدید، عکس پروفایل'),
        _buildSettingItem(Icons.phonelink_lock, 'دستگاه‌های فعال', 'مدیریت دستگاه‌های وارد شده'),
        const Divider(color: Colors.grey),
        
        const Text('تنظیمات پیام‌ها', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        _buildSwitchItem('اعلان‌ها', 'نمایش اعلان پیام‌های جدید', true),
        _buildSwitchItem('لرزش', 'لرزش هنگام دریافت پیام', true),
        _buildSettingItem(Icons.wallpaper, 'پس‌زمینه چت', 'تغییر تصویر پس‌زمینه'),
        _buildSettingItem(Icons.text_fields, 'اندازه فونت', 'کوچک، متوسط، بزرگ'),
        _buildSettingItem(Icons.emoji_emotions, 'استیکرها و ایموجی‌ها', 'مدیریت استیکرها'),
        const Divider(color: Colors.grey),

        const Text('تنظیمات عمومی', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        _buildSettingItem(Icons.language, 'زبان برنامه', 'فارسی، انگلیسی'),
        _buildSettingItem(Icons.dark_mode, 'حالت تاریک', 'تغییر تم برنامه'),
        _buildSettingItem(Icons.data_usage, 'مصرف داده', 'مدیریت دانلود خودکار'),
        _buildSettingItem(Icons.cleaning_services, 'پاک کردن حافظه کش', 'آزادسازی فضای ذخیره‌سازی'),
        const Divider(color: Colors.grey),

        const Text('پشتیبانی', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        _buildSettingItem(Icons.help_outline, 'سوالات متداول', 'پاسخ به سوالات شما'),
        _buildSettingItem(Icons.support_agent, 'پشتیبانی', 'ارتباط با تیم پینگ چت'),
        _buildSettingItem(Icons.info_outline, 'درباره ما', 'نسخه 1.0.0'),
        const SizedBox(height: 20),
        TextButton.icon(
          onPressed: () async { await ApiService.logout(); if (context.mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const AuthScreen()), (route) => false); },
          icon: const Icon(Icons.exit_to_app, color: Colors.red),
          label: const Text('خروج از حساب کاربری', style: TextStyle(color: Colors.red, fontSize: 16)),
        )
      ],
    );
  }

  Widget _buildSettingItem(IconData icon, String title, String subtitle) {
    return ListTile(
      leading: Icon(icon, color: AppColors.secondary),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      subtitle: Text(subtitle, style: const TextStyle(color: Colors.grey, fontSize: 12)),
      trailing: const Icon(Icons.chevron_left, color: Colors.grey),
      onTap: () {},
    );
  }

  Widget _buildSwitchItem(String title, String subtitle, bool initialValue) {
    return StatefulBuilder(
      builder: (context, setState) {
        bool val = initialValue;
        return SwitchListTile(
          value: val,
          activeColor: AppColors.primary,
          title: Text(title, style: const TextStyle(color: Colors.white)),
          subtitle: Text(subtitle, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          onChanged: (v) => setState(() => val = v),
        );
      }
    );
  }
}