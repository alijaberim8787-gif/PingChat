import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/constants/app_colors.dart';
import '../services/api_service.dart';

class ChatScreen extends StatefulWidget {
  final Map<String, dynamic> currentUser;
  final int contactId;
  final String contactName;

  const ChatScreen({super.key, required this.currentUser, required this.contactId, required this.contactName});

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
  Timer? _pollingTimer;

  int get _currentUserId => int.tryParse(widget.currentUser['id'].toString()) ?? 0;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    // هر 3 ثانیه پیام‌های جدید را چک میکند
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) _loadMessages(silent: true);
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool get _isNearBottom {
    if (!_scrollController.hasClients) return true;
    return _scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 100;
  }

  Future<void> _loadMessages({bool silent = false}) async {
    if (_isFetching) return;
    _isFetching = true;
    try {
      final remoteMessages = await ApiService.getMessages(_currentUserId, widget.contactId);
      if (!mounted) return;

      // پیام‌هایی که در حال ارسال هستند را نگه میداریم تا ناپدید نشوند
      final pendingLocals = _messages.where((m) => m is Map && m['local_id'] != null).toList();
      
      final merged = <String, dynamic>{};
      for (var msg in remoteMessages) { merged[msg['id'].toString()] = msg; }
      for (var msg in pendingLocals) { merged[msg['local_id'].toString()] = msg; }

      setState(() {
        _messages = merged.values.toList();
        _isLoading = false;
      });

      if (_isNearBottom || !silent) _scrollToBottom();
    } catch (e) {
      if (mounted && !silent) setState(() => _isLoading = false);
    } finally {
      _isFetching = false;
    }
  }

  Future<void> _sendMessage() async {
    if (_isSending) return;
    final text = _msgController.text.trim();
    if (text.isEmpty) return;

    final localId = 'local_${DateTime.now().microsecondsSinceEpoch}';
    final localMessage = <String, dynamic>{
      'local_id': localId,
      'sender_id': _currentUserId,
      'receiver_id': widget.contactId,
      'text': text,
      'time': 'در حال ارسال',
    };

    setState(() { _isSending = true; _messages.add(localMessage); });
    _msgController.clear();
    _scrollToBottom();

    try {
      final saved = await ApiService.sendMessage(widget.contactId, text, clientMessageId: localId);
      if (!mounted) return;

      setState(() {
        final index = _messages.indexWhere((m) => m is Map && m['local_id'] == localId);
        if (index != -1) _messages[index] = saved;
      });
      _loadMessages(silent: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        final index = _messages.indexWhere((m) => m is Map && m['local_id'] == localId);
        if (index != -1) _messages[index]['time'] = 'ارسال نشد';
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: Colors.redAccent));
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(_scrollController.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.colorScheme.surface.withOpacity(0.8),
        elevation: 0,
        leading: IconButton(icon: Icon(Icons.arrow_back, color: theme.colorScheme.onSurface), onPressed: () => Navigator.pop(context)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.contactName, style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.bold)),
            const Text('آنلاین', style: TextStyle(color: AppColors.secondary, fontSize: 12)),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Column(
              children: [
                Expanded(
                  child: _messages.isEmpty
                      ? const Center(child: Text('شروع به پیام دادن کنید...', style: TextStyle(color: Colors.grey)))
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) {
                            final msg = _messages[index];
                            final isMe = msg['sender_id']?.toString() == _currentUserId.toString();
                            final isFailed = msg['time'] == 'ارسال نشد';
                            
                            return Align(
                              alignment: isMe ? Alignment.centerLeft : Alignment.centerRight,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                                decoration: BoxDecoration(
                                  gradient: isMe && !isFailed ? AppColors.neonGradient : null,
                                  color: isFailed ? Colors.redAccent : (isMe ? null : (isDark ? AppColors.surface : Colors.grey[300])),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(20),
                                    topRight: const Radius.circular(20),
                                    bottomLeft: isMe ? Radius.zero : const Radius.circular(20),
                                    bottomRight: isMe ? const Radius.circular(20) : Radius.zero,
                                  ),
                                  boxShadow: isMe && !isFailed ? [BoxShadow(color: AppColors.primary.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))] : null,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(msg['text'] ?? '', style: TextStyle(color: isMe || isFailed ? Colors.white : (isDark ? Colors.white : Colors.black), fontSize: 15)),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(msg['time'] ?? '', style: TextStyle(color: isMe || isFailed ? Colors.white70 : Colors.grey, fontSize: 10)),
                                        if (isMe && !isFailed) ...[const SizedBox(width: 4), const Icon(Icons.done_all, size: 14, color: Colors.white70)]
                                      ],
                                    )
                                  ],
                                ),
                              ),
                            ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.1);
                          },
                        ),
                ),
                
                // نوار ارسال پیام
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border(top: BorderSide(color: Colors.white.withOpacity(0.1))),
                  ),
                  child: SafeArea(
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.attach_file, color: AppColors.secondary), 
                          onPressed: () {},
                        ),
                        Expanded(
                          child: TextField(
                            controller: _msgController,
                            style: TextStyle(color: theme.colorScheme.onSurface),
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _sendMessage(),
                            decoration: InputDecoration(
                              hintText: 'پیام خود را بنویسید...', 
                              hintStyle: const TextStyle(color: Colors.grey),
                              border: InputBorder.none, 
                              filled: true, 
                              fillColor: theme.scaffoldBackgroundColor, 
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: _sendMessage,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: const BoxDecoration(gradient: AppColors.neonGradient, shape: BoxShape.circle),
                            child: _isSending 
                              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.send_rounded, color: Colors.white, size: 24),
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