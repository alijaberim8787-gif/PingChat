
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
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<dynamic> _messages = [];

  bool _isLoading = true;
  bool _isFetching = false;
  bool _isSending = false;
  bool _refreshQueued = false;

  Timer? _pollingTimer;

  int _requestVersion = 0;
  int _localMessageCounter = 0;

  int get _currentUserId =>
      int.tryParse(widget.currentUser['id'].toString()) ?? 0;

  @override
  void initState() {
    super.initState();

    _loadMessages();

    _pollingTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _loadMessages(silent: true),
    );
  }

  Future<void> _loadMessages({bool silent = false}) async {
    if (_isFetching) {
      _refreshQueued = true;
      return;
    }

    _isFetching = true;
    final versionAtStart = _requestVersion;

    try {
      final remoteMessages = await ApiService.getMessages(
        _currentUserId,
        widget.contactId,
      );

      if (!mounted) return;

      // اگر هنگام دریافت، پیام جدیدی ارسال شده باشد،
      // پاسخ قدیمی نباید وضعیت جدید صفحه را بازنویسی کند.
      if (versionAtStart != _requestVersion) {
        _refreshQueued = true;
        return;
      }

      setState(() {
        _messages = List<dynamic>.from(remoteMessages);
        _isLoading = false;
      });

      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;

      if (!silent) {
        setState(() {
          _isLoading = false;
        });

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
        Future.microtask(
          () => _loadMessages(silent: true),
        );
      }
    }
  }

  Future<void> _sendMessage() async {
    if (_isSending) return;

    final text = _msgController.text.trim();

    if (text.isEmpty) return;

    if (_currentUserId <= 0 || widget.contactId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('اطلاعات حساب کاربری معتبر نیست'),
        ),
      );
      return;
    }

    final localId =
        'local_${DateTime.now().microsecondsSinceEpoch}_'
        '${_localMessageCounter++}';

    final now = DateTime.now();

    final localMessage = <String, dynamic>{
      'local_id': localId,
      'sender_id': _currentUserId,
      'receiver_id': widget.contactId,
      'text': text,
      'time':
          '${now.hour.toString().padLeft(2, '0')}:'
          '${now.minute.toString().padLeft(2, '0')}',
      'status': 'sending',
    };

    setState(() {
      _isSending = true;
      _messages.add(localMessage);
    });

    _requestVersion++;
    _msgController.clear();
    _scrollToBottom();

    try {
      final success = await ApiService.sendMessage(
        _currentUserId,
        widget.contactId,
        text,
      );

      if (!mounted) return;

      if (!success) {
        setState(() {
          _messages.removeWhere(
            (message) =>
                message is Map &&
                message['local_id'] == localId,
          );
        });

        _msgController.text = text;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('پیام ارسال نشد. دوباره تلاش کنید.'),
          ),
        );

        return;
      }

      setState(() {
        for (final message in _messages) {
          if (message is Map &&
              message['local_id'] == localId) {
            message['status'] = 'sent';
          }
        }
      });

      _requestVersion++;

      // پس از ارسال موفق، دوباره از سرور دریافت می‌کنیم.
      await _loadMessages(silent: true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _messages.removeWhere(
          (message) =>
              message is Map &&
              message['local_id'] == localId,
        );
      });

      _msgController.text = text;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'ارتباط با سرور برقرار نشد؛ پیام ارسال نشد.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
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

  String _messageText(dynamic message) {
    if (message is! Map) return '';
    return message['text']?.toString() ?? '';
  }

  String _messageTime(dynamic message) {
    if (message is! Map) return '';

    return message['time']?.toString() ??
        message['created_at']?.toString() ??
        '';
  }

  bool _isMyMessage(dynamic message) {
    if (message is! Map) return false;

    return message['sender_id']?.toString() ==
        _currentUserId.toString();
  }

  bool _isLocalMessage(dynamic message) {
    return message is Map && message.containsKey('local_id');
  }

  Widget _buildMessage(dynamic message, bool isDark) {
    final isMe = _isMyMessage(message);
    final isLocal = _isLocalMessage(message);

    final status = message is Map
        ? message['status']?.toString()
        : null;

    return Align(
      alignment:
          isMe ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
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
                      status == 'sent'
                          ? 'ارسال شد'
                          : 'در حال ارسال',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 9,
                      ),
                    ),
                  ),
                Text(
                  _messageTime(message),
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
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _msgController.dispose();
    _scrollController.dispose();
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
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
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
                          style: TextStyle(
                            color: Colors.grey,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          return _buildMessage(
                            _messages[index],
                            isDark,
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
                        hintStyle: const TextStyle(
                          color: Colors.grey,
                        ),
                        border: InputBorder.none,
                        filled: true,
                        fillColor: theme.scaffoldBackgroundColor,
                        contentPadding:
                            const EdgeInsets.symmetric(
                          horizontal: 16,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(24),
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
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.primary,
                            AppColors.secondary,
                          ],
                        ),
                        shape: BoxShape.circle,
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
