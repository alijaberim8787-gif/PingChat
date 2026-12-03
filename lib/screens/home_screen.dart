import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/constants/app_colors.dart';
import 'chat_screen.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  // داده‌های تستی برای شبیه‌سازی لیست چت‌ها طبق عکس
  final List<Map<String, dynamic>> dummyChats = [
    {'name': 'گروه دوستان', 'msg': 'علی: سلام بچه‌ها', 'time': '21:45', 'unread': 12, 'isGroup': true},
    {'name': 'کانال اخبار', 'msg': 'آخرین اخبار ایران...', 'time': '20:30', 'unread': 3, 'isChannel': true},
    {'name': 'سارا', 'msg': 'تا فردا می‌بینمت 😊', 'time': '19:20', 'unread': 0, 'isGroup': false},
    {'name': 'مهدی', 'msg': 'باشه حتما', 'time': '18:10', 'unread': 0, 'isGroup': false},
    {'name': 'گیم پارتی', 'msg': 'شروع شد!', 'time': '17:50', 'unread': 0, 'isGroup': true},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('پینگ چت', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.search, color: Colors.white), onPressed: () {}),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildChatsList(), // تب اول: چت‌ها
          const Center(child: Text('تماس‌ها', style: TextStyle(color: Colors.white))), // تب دوم: تماس‌ها
          const Center(child: Text('گروه‌ها', style: TextStyle(color: Colors.white))), // تب سوم: گروه‌ها
          _buildProfile(), // تب چهارم: تنظیمات/پروفایل
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: Colors.grey,
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'چت‌ها'),
          BottomNavigationBarItem(icon: Icon(Icons.call), label: 'تماس‌ها'),
          BottomNavigationBarItem(icon: Icon(Icons.group), label: 'گروه‌ها'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'تنظیمات'),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {},
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add_comment, color: Colors.white),
      ),
    );
  }

  Widget _buildChatsList() {
    return ListView.builder(
      padding: const EdgeInsets.only(top: 10),
      itemCount: dummyChats.length,
      itemBuilder: (context, index) {
        final chat = dummyChats[index];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.primary.withOpacity(0.2),
            child: Icon(chat['isGroup'] == true ? Icons.group : (chat['isChannel'] == true ? Icons.campaign : Icons.person), color: AppColors.secondary),
          ),
          title: Text(chat['name'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          subtitle: Text(chat['msg'], style: const TextStyle(color: AppColors.textSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(chat['time'], style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              const SizedBox(height: 6),
              if (chat['unread'] > 0)
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  child: Text(chat['unread'].toString(), style: const TextStyle(color: Colors.white, fontSize: 10)),
                )
            ],
          ),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(contactName: chat['name']))),
        ).animate().fadeIn(delay: (index * 100).ms).slideX(begin: 0.1);
      },
    );
  }

  Widget _buildProfile() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 20),
          CircleAvatar(
            radius: 50,
            backgroundColor: AppColors.primary.withOpacity(0.2),
            child: const Icon(Icons.person, size: 60, color: AppColors.primary),
          ),
          const SizedBox(height: 16),
          Text(widget.user['displayName'] ?? 'کاربر', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
          Text('@${widget.user['username']}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 16)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
            child: Text('ID: ${widget.user['pingId']}', style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 30),
          _buildSettingItem(Icons.person, 'پروفایل من'),
          _buildSettingItem(Icons.group, 'گروه‌های من'),
          _buildSettingItem(Icons.campaign, 'کانال‌های من'),
          _buildSettingItem(Icons.bookmark, 'پیام‌های ذخیره شده'),
          _buildSettingItem(Icons.settings, 'تنظیمات'),
          const SizedBox(height: 20),
          TextButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.logout, color: Colors.red),
            label: const Text('خروج از حساب', style: TextStyle(color: Colors.red)),
          )
        ],
      ),
    );
  }

  Widget _buildSettingItem(IconData icon, String title) {
    return ListTile(
      leading: Icon(icon, color: AppColors.textSecondary),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      trailing: const Icon(Icons.chevron_left, color: AppColors.textSecondary),
      onTap: () {},
    );
  }
}
