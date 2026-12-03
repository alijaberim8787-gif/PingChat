
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  final TextEditingController _msgController = TextEditingController();

  List<dynamic> _messages = [];
  List<Map<String, dynamic>> _pendingMessages = [];

  bool _isLoading = true;
  bool _isFetching = false;
  bool _isSending = false;
  bool _refreshQueued = false;

  int _messageRevision = 0;
  Timer? _pollingTimer;

  int get _currentUserId =>
      int.tryParse(widget.currentUser['id'].toString()) ?? 0;

  String get _storageKey {
    final ids = [_currentUserId, widget.contactId]..sort();
    return 'pending_messages_${ids[0]}_${ids[1]}';
  }

  @override
  void initState() {
    super.initState();

    _initializeChat();

    _pollingTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _loadMessages(silent: true),
    );
  }

  Future<void> _initializeChat() async {
    await _loadPendingMessages();
    await _loadMessages();
  }

  Future<void> _loadPendingMessages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_storageKey);

      if (saved == null) return;

      final decoded = jsonDecode(saved);

      if (decoded is List) {
        _pendingMessages = decoded
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    } catch (_) {
      _pendingMessages = [];
    }
  }

  Future<void> _savePendingMessages() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _storageKey,
      jsonEncode(_pendingMessages),
    );
  }

  bool _sameMessage(dynamic message, Map<String, dynamic> pending) {
    if (message is! Map) return false;

    final sender = message['sender_id']?.toString();
    final text = message['text']?.toString();

    return sender == pending['sender_id']?.toString() &&
        text == pending['text']?.toString();
  }

  Future<void> _loadMessages({bool silent = false}) async {
    if (_isFetching) {
      _refreshQueued = true;
      return;
    }

    _isFetching = true;
    final revisionAtStart = _messageRevision;

    try {
      final remoteMessages = await ApiService.getMessages(
        _currentUserId,
        widget.contactId,
      );

      if (!mounted) return;

      // اگر بعد از شروع این درخواست پیامی ارسال شده باشد،
      // پاسخ قدیمی اجازه جایگزین کردن لیست را ندارد.
      if (revisionAtStart != _messageRevision) {
        _refreshQueued = true;
        return;
      }

      final remainingPending = <Map<String, dynamic>>[];

      for (final pending in _pendingMessages) {
        final matchingCount = remoteMessages
            .where((message) => _sameMessage(message, pending))
            .length;

        final baselineCount =
            int.tryParse(pending['baseline_count'].toString()) ?? 0;

        // وقتی پیام واقعاً در پاسخ سرور دیده شد،
        // نسخه محلی آن حذف می‌شود تا تکراری نشود.
        if (matchingCount <= baselineCount) {
          remainingPending.add(pending);
        }
      }

      _pendingMessages = remainingPending;
      await _savePendingMessages();

      if (!mounted) return;

      setState(() {
        _messages = [
          ...remoteMessages,
          ..._pendingMessages,
        ];
        _isLoading = false;
      });
    } catch (e) {
      if (mounted && !silent) {
        setState(() => _isLoading = false);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('دریافت پیام‌ها با مشکل مواجه شد'),
          ),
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

    final baselineCount = _messages
        .where((message) =>
            _sameMessage(message, {
              'sender_id': _currentUserId,
              'text': text,
            }))
        .length;

    final now = DateTime.now();

    final pending = <String, dynamic>{
      'local_id': now.microsecondsSinceEpoch.toString(),
      'sender_id': _currentUserId,
      'text': text,
      'time': '${now.hour.toString().padLeft(2, '0')}:'
          '${now.minute.toString().padLeft(2, '0')}',
      'baseline_count': baselineCount,
      'status': 'sending',
    };

    setState(() {
      _isSending = true;
      _pendingMessages.add(pending);
      _messages.add(pending);
    });

    _messageRevision++;

    await _savePendingMessages();

    try {
      final success = await ApiService.sendMessage(
        _currentUserId,
        widget.contactId,
        text,
      );

      if (!mounted) return;

      if (!success) {
        _pendingMessages.removeWhere(
          (item) => item['local_id'] == pending['local_id'],
        );

        _messages.removeWhere(
          (item) =>
              item is Map &&
              item['local_id'] == pending['local_id'],
        );

        await _savePendingMessages();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('پیام ارسال نشد. دوباره تلاش کنید.'),
          ),
        );
      } else {
        pending['status'] = 'sent';

        if (_msgController.text.trim() == text) {
          _msgController.clear();
        }

        await _savePendingMessages();
      }

      _messageRevision++;

      if (mounted) {
        setState(() {});
        await _loadMessages(silent: true);
      }
    } catch (e) {
      if (!mounted) return;

      _pendingMessages.removeWhere(
        (item) => item['local_id'] == pending['local_id'],
      );

      _messages.removeWhere(
        (item) =>
            item is Map &&
            item['local_id'] == pending['local_id'],
      );

      await _savePendingMessages();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ارتباط با سرور برقرار نشد؛ پیام ارسال نشد.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _msgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.colorScheme.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: theme.colorScheme.onSurface,
          ),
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
              const Text(
                'فقط خودتان این پیام‌ها را می‌بینید',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              )
            else
              const Text(
                'آنلاین',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                ),
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primary,
                    ),
                  )
                : _messages.isEmpty
                    ? const Center(
                        child: Text(
                          'شروع به پیام دادن کنید...',
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final msg = _messages[index];

                          final isMe =
                              msg['sender_id']?.toString() ==
                                  _currentUserId.toString();

                          final messageText =
                              msg['text']?.toString() ?? '';

                          final messageTime =
                              msg['time']?.toString() ??
                                  msg['created_at']?.toString() ??
                                  '';

                          final isPending =
                              msg is Map && msg.containsKey('local_id');

                          final isFailed =
                              msg is Map && msg['status'] == 'failed';

                          return Align(
                            alignment: isMe
                                ? Alignment.centerLeft
                                : Alignment.centerRight,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.of(context).size.width * 0.75,
                              ),
                              decoration: BoxDecoration(
                                gradient: isMe
                                    ? const LinearGradient(
                                        colors: [
                                          AppColors.primary,
                                          AppColors.secondary,
                                        ],
                                      )
                                    : null,
                                color: isMe
                                    ? null
                                    : (isDark
                                        ? AppColors.surface
                                        : Colors.grey[300]),
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(16),
                                  topRight: const Radius.circular(16),
                                  bottomLeft: isMe
                                      ? Radius.zero
                                      : const Radius.circular(16),
                                  bottomRight: isMe
                                      ? const Radius.circular(16)
                                      : Radius.zero,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    messageText,
                                    style: TextStyle(
                                      color: isMe
                                          ? Colors.white
                                          : (isDark
                                              ? Colors.white
                                              : Colors.black),
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isPending)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(left: 5),
                                          child: Text(
                                            isFailed
                                                ? 'ارسال ناموفق'
                                                : (msg['status'] == 'sent'
                                                    ? 'در انتظار همگام‌سازی'
                                                    : 'در حال ارسال'),
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 9,
                                            ),
                                          ),
                                        ),
                                      Text(
                                        messageTime,
                                        style: TextStyle(
                                          color: isMe
                                              ? Colors.white70
                                              : Colors.grey,
                                          fontSize: 10,
                                        ),
                                      ),
                                      if (isMe) ...[
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.done,
                                          size: 14,
                                          color: Colors.white70,
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ).animate().fadeIn(
                                duration: 200.ms,
                              );
                        },
                      ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            color: theme.colorScheme.surface,
            child: SafeArea(
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.attach_file,
                      color: Colors.grey,
                    ),
                    onPressed: () {},
                  ),
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: InputDecoration(
                        hintText: 'پیام بنویسید...',
                        hintStyle: const TextStyle(color: Colors.grey),
                        border: InputBorder.none,
                        filled: true,
                        fillColor: theme.scaffoldBackgroundColor,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                        ),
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
                    onTap: _isSending ? null : _sendMessage,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            AppColors.primary,
                            AppColors.secondary,
                          ],
                        ),
                        shape: BoxShape.circle,
                        color: _isSending ? Colors.grey : null,
                      ),
                      child: _isSending
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.send_rounded,
                              color: Colors.white,
                              size: 24,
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
}
