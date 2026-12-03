import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/constants/app_colors.dart';
import '../services/api_service.dart';

class ChatScreen extends StatefulWidget {
  final Map<String, dynamic> currentUser;
  final int contactId;
  final String contactName;

  const ChatScreen({
    super.key,
    required this.currentUser,
    required this.contactId,
    required this.contactName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _msgController = TextEditingController();
  final _scrollController = ScrollController();
  List<dynamic> _messages = [];
  bool _isLoading = true;
  bool _isFetching = false;
  bool _isSending = false;
  bool _refreshQueued = false;
  Timer? _pollingTimer;
  int _localMessageCounter = 0;

  int get _currentUserId => int.tryParse(widget.currentUser['id'].toString()) ?? 0;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (_) => _loadMessages(silent: true));
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages({bool silent = false}) async {
    if (_isFetching) {
      _refreshQueued = true;
      return;
    }
    _isFetching = true;
    try {
      final remoteMessages = await ApiService.getMessages(_currentUserId, widget.contactId);
      if (!mounted) return;

      // پیام‌های محلی که هنوز در حال ارسال هستند را نگه می‌داریم.
      final pendingLocals = _messages
          .where((m) => m is Map && m['local_id'] != null)
          .toList();

      setState(() {
        _messages = [...remoteMessages, ...pendingLocals];
        _isLoading = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('دریافت پیام‌ها با مشکل مواجه شد')),
        );
      }
    } finally {
      _isFetching = false;
      if (_refreshQueued && mounted) {
        _refreshQueued = false;
        Future.microtask(() => _loadMessages(silent: true));
      }
    }
  }

  Future<void> _sendMessage() async {
    if (_isSending) return;
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    if (_currentUserId <= 0 || widget.contactId <= 0) {
      _showSnack('اطلاعات حساب کاربری معتبر نیست');
      return;
    }

    final localId = 'local_${DateTime.now().microsecondsSinceEpoch}_${_localMessageCounter++}';
    final now = DateTime.now();
    final localMessage = <String, dynamic>{
      'local_id': localId,
      'sender_id': _currentUserId,
      'receiver_id': widget.contactId,
      'text': text,
      'time': '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
      'status': 'sending',
    };

    setState(() {
      _isSending = true;
      _messages.add(localMessage);
    });
    _msgController.clear();
    _scrollToBottom();

    try {
      final saved = await ApiService.sendMessage(
        _currentUserId,
        widget.contactId,
        text,
        clientMessageId: localId,
      );
      if (!mounted) return;

      if (saved == null) {
        // ارسال ناموفق: پیام محلی حذف و متن بازگردانده می‌شود.
        setState(() {
          _messages.removeWhere((m) => m is Map && m['local_id'] == localId);
        });
        _msgController.text = text;
        _showSnack('پیام ارسال نشد. دوباره تلاش کنید.');
        return;
      }

      // جایگزینی پیام محلی با پیام ذخیره‌شده در سرور.
      setState(() {
        final index = _messages.indexWhere((m) => m is Map && m['local_id'] == localId);
        if (index != -1) {
          _messages[index] = saved;
        } else {
          _messages.add(saved);
        }
      });
      // یک بار دیگر از سرور می‌خوانیم تا با سایر دستگاه‌ها همگام شویم.
      await _loadMessages(silent: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.removeWhere((m) => m is Map && m['local_id'] == localId);
      });
      _msgController.text = text;
      _showSnack('ارتباط با سرور برقرار نشد؛ پیام ارسال نشد.');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  String _messageText(dynamic m) => m is Map ? (m['text']?.toString() ?? '') : '';
  String _messageTime(dynamic m) => m is Map
      ? (m['time']?.toString() ?? m['created_at']?.toString() ?? '')
      : '';

  bool _isMyMessage(dynamic m) =>
      m is Map && m['sender_id']?.toString() == _currentUserId.toString();

  bool _isLocalMessage(dynamic m) => m is Map && m['local_id'] != null;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.colorScheme.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: theme.colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.contactName,
              style: TextStyle(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (widget.contactId == _currentUserId)
              const Text('فقط خودتان این پیام‌ها را می‌بینید',
                  style: TextStyle(color: Colors.grey, fontSize: 12))
            else
              const Text('آنلاین',
                  style: TextStyle(color: AppColors.primary, fontSize: 12)),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Column(
              children: [
                Expanded(
                  child: _messages.isEmpty
                      ? const Center(
                          child: Text('شروع به پیام دادن کنید...',
                              style: TextStyle(color: Colors.grey)))
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) {
                            final message = _messages[index];
                            final isMe = _isMyMessage(message);
                            final isLocal = _isLocalMessage(message);
                            final status = message is Map ? message['status']?.toString() : null;

                            return Align(
                              alignment: isMe ? Alignment.centerLeft : Alignment.centerRight,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                constraints: BoxConstraints(
                                  maxWidth: MediaQuery.of(context).size.width * 0.75,
                                ),
                                decoration: BoxDecoration(
                                  gradient: isMe
                                      ? const LinearGradient(colors: [
                                          AppColors.primary,
                                          AppColors.secondary,
                                        ])
                                      : null,
                                  color: isMe
                                      ? null
                                      : (isDark ? AppColors.surface : Colors.grey[300]),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(16),
                                    topRight: const Radius.circular(16),
                                    bottomLeft:
                                        isMe ? Radius.zero : const Radius.circular(16),
                                    bottomRight:
                                        isMe ? const Radius.circular(16) : Radius.zero,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      _messageText(message),
                                      style: TextStyle(
                                        color: isMe
                                            ? Colors.white
                                            : (isDark ? Colors.white : Colors.black),
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (isLocal)
                                          Padding(
                                            padding: const EdgeInsets.only(left: 5),
                                            child: Text(
                                              status == 'sent' ? 'ارسال شد' : 'در حال ارسال',
                                              style: const TextStyle(
                                                  color: Colors.white70, fontSize: 9),
                                            ),
                                          ),
                                        Text(
                                          _messageTime(message),
                                          style: TextStyle(
                                            color: isMe ? Colors.white70 : Colors.grey,
                                            fontSize: 10,
                                          ),
                                        ),
                                        if (isMe) ...[
                                          const SizedBox(width: 4),
                                          const Icon(Icons.done_all,
                                              size: 14, color: Colors.white70),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.2);
                          },
                        ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: theme.colorScheme.surface,
                  child: SafeArea(
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.attach_file, color: Colors.grey),
                          onPressed: () {
                            _showSnack('ارسال فایل در نسخه بعدی فعال می‌شود');
                          },
                        ),
                        Expanded(
                          child: TextField(
                            controller: _msgController,
                            style: TextStyle(color: theme.colorScheme.onSurface),
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _sendMessage(),
                            decoration: InputDecoration(
                              hintText: 'پیام بنویسید...',
                              hintStyle: const TextStyle(color: Colors.grey),
                              border: InputBorder.none,
                              filled: true,
                              fillColor: theme.scaffoldBackgroundColor,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: _sendMessage,
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [AppColors.primary, AppColors.secondary],
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: _isSending
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded,
                                    color: Colors.white, size: 24),
                          ),
                        ).animate().scale(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}