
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
  final TextEditingController _msgController =
      TextEditingController();

  final ScrollController _scrollController =
      ScrollController();

  List<Map<String, dynamic>> _messages = [];

  bool _isLoading = true;
  bool _isFetching = false;

  String? _syncError;

  Timer? _pollingTimer;

  int get _currentUserId =>
      int.tryParse(widget.currentUser['id'].toString()) ?? 0;

  String get _storageKey =>
      'pingchat_messages_${_currentUserId}_${widget.contactId}';

  @override
  void initState() {
    super.initState();

    _initializeChat();

    _pollingTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) {
        if (mounted) {
          _loadMessages(silent: true);
        }
      },
    );
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ---------------- LOCAL STORAGE ----------------

  Future<void> _initializeChat() async {
    await _loadLocalMessages();

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });

    _scrollToBottom();

    // بعد از نمایش پیام‌های ذخیره‌شده،
    // اطلاعات سرور را دریافت می‌کنیم.
    await _loadMessages(silent: true);
  }

  Future<void> _loadLocalMessages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_storageKey);

      if (saved == null || saved.isEmpty) return;

      final decoded = jsonDecode(saved);

      if (decoded is! List) return;

      final loaded = decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      // اگر برنامه هنگام ارسال بسته شده باشد،
      // پیام حذف نمی‌شود و امکان تلاش مجدد دارد.
      for (final message in loaded) {
        if (message['status'] == 'sending') {
          message['status'] = 'failed';
          message['error'] =
              'وضعیت ارسال مشخص نیست. برای بررسی دوباره تلاش کنید.';
          message['time'] = 'ارسال تأیید نشد';
        }
      }

      if (!mounted) return;

      setState(() {
        _messages = loaded;
      });

      await _saveLocalMessages();
    } catch (e) {
      debugPrint('Load local messages error: $e');
    }
  }

  Future<void> _saveLocalMessages() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString(
        _storageKey,
        jsonEncode(_messages),
      );
    } catch (e) {
      debugPrint('Save local messages error: $e');
    }
  }

  // ---------------- MESSAGE HELPERS ----------------

  String _newLocalId() {
    return 'local_${DateTime.now().microsecondsSinceEpoch}';
  }

  String _messageText(Map<String, dynamic> message) {
    return (message['text'] ??
            message['message'] ??
            message['body'] ??
            '')
        .toString();
  }

  Map<String, dynamic> _normalizeRemoteMessage(
    Map<String, dynamic> message,
  ) {
    final normalized = Map<String, dynamic>.from(message);

    normalized['sender_id'] =
        normalized['sender_id'] ??
        normalized['senderId'] ??
        normalized['user_id'] ??
        normalized['from_id'];

    normalized['receiver_id'] =
        normalized['receiver_id'] ??
        normalized['receiverId'] ??
        normalized['to_id'];

    normalized['text'] = _messageText(normalized);

    normalized['time'] =
        normalized['time'] ??
        normalized['created_at'] ??
        normalized['createdAt'] ??
        normalized['timestamp'] ??
        '';

    return normalized;
  }

  bool _sameMessage(
    Map<String, dynamic> local,
    Map<String, dynamic> remote,
  ) {
    final remoteId = remote['id']?.toString();

    final localServerId = local['id']?.toString();

    if (remoteId != null &&
        remoteId.isNotEmpty &&
        localServerId == remoteId) {
      return true;
    }

    final remoteClientId =
        remote['client_message_id']?.toString() ??
        remote['clientMessageId']?.toString();

    final localId = local['local_id']?.toString();

    if (remoteClientId != null &&
        localId != null &&
        remoteClientId == localId) {
      return true;
    }

    return false;
  }

  bool get _isNearBottom {
    if (!_scrollController.hasClients) return true;

    return _scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 120;
  }

  // ---------------- LOAD MESSAGES ----------------

  Future<void> _loadMessages({
    bool silent = false,
  }) async {
    if (_isFetching || _currentUserId == 0) return;

    _isFetching = true;

    try {
      final remoteMessages = await ApiService.getMessages(
        _currentUserId,
        widget.contactId,
      );

      if (!mounted) return;

      final shouldScroll = _isNearBottom;

      // نکته مهم:
      // اینجا هیچ‌وقت فهرست محلی را با فهرست سرور
      // جایگزین نمی‌کنیم.
      // فقط پیام‌های سرور را به پیام‌های موجود اضافه
      // یا با نسخه محلی همان پیام ادغام می‌کنیم.

      final merged = List<Map<String, dynamic>>.from(
        _messages,
      );

      for (final rawMessage in remoteMessages) {
        final remote = _normalizeRemoteMessage(rawMessage);

        final index = merged.indexWhere(
          (local) => _sameMessage(local, remote),
        );

        if (index >= 0) {
          final old = merged[index];

          merged[index] = {
            ...old,
            ...remote,
            'local_id': old['local_id'],
            'status': 'sent',
            'error': null,
          };
        } else {
          final senderId =
              remote['sender_id']?.toString();

          merged.add({
            ...remote,
            'status': senderId == _currentUserId.toString()
                ? 'sent'
                : 'received',
          });
        }
      }

      if (!mounted) return;

      setState(() {
        _messages = merged;
        _syncError = null;
      });

      await _saveLocalMessages();

      if (shouldScroll) {
        _scrollToBottom();
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _syncError = e.toString().replaceFirst(
          'Exception: ',
          '',
        );
      });

      // در صورت خطا، پیام‌های قبلی دست‌نخورده باقی می‌مانند.
      debugPrint('Message sync error: $e');
    } finally {
      _isFetching = false;
    }
  }

  // ---------------- SEND MESSAGE ----------------

  Future<void> _sendMessage() async {
    final text = _msgController.text.trim();

    if (text.isEmpty) return;

    if (_currentUserId == 0) {
      _showError('شناسه حساب کاربری معتبر نیست.');
      return;
    }

    final localId = _newLocalId();

    final message = <String, dynamic>{
      'local_id': localId,
      'sender_id': _currentUserId,
      'receiver_id': widget.contactId,
      'text': text,
      'time': 'در حال ارسال',
      'status': 'sending',
      'error': null,
      'created_at': DateTime.now().toIso8601String(),
    };

    // اول پیام را در صفحه قرار می‌دهیم.
    setState(() {
      _messages.add(message);
    });

    _msgController.clear();
    _scrollToBottom();

    // سپس قبل از درخواست اینترنتی ذخیره‌اش می‌کنیم.
    await _saveLocalMessages();

    // ارسال این پیام مستقل از پیام‌های دیگر است.
    _transmitMessage(localId);
  }

  Future<void> _transmitMessage(String localId) async {
    final index = _messages.indexWhere(
      (message) => message['local_id'] == localId,
    );

    if (index == -1) return;

    final message = _messages[index];

    final text = _messageText(message);

    if (text.isEmpty) {
      _setMessageFailed(
        localId,
        'متن پیام خالی است.',
      );
      return;
    }

    setState(() {
      message['status'] = 'sending';
      message['time'] = 'در حال ارسال';
      message['error'] = null;
    });

    await _saveLocalMessages();

    try {
      final saved = await ApiService.sendMessage(
        _currentUserId,
        widget.contactId,
        text,
        clientMessageId: localId,
      );

      if (!mounted) return;

      final currentIndex = _messages.indexWhere(
        (item) => item['local_id'] == localId,
      );

      if (currentIndex == -1) return;

      final oldMessage = _messages[currentIndex];

      setState(() {
        _messages[currentIndex] = {
          ...oldMessage,
          ...saved,
          'local_id': localId,
          'sender_id': saved['sender_id'] ?? _currentUserId,
          'receiver_id':
              saved['receiver_id'] ?? widget.contactId,
          'text': saved['text'] ?? text,
          'status': 'sent',
          'error': null,
          'time': saved['time'] ??
              saved['created_at'] ??
              'ارسال شد',
        };
      });

      await _saveLocalMessages();

      // دریافت مجدد برای همگام‌سازی با نسخه سرور.
      // اگر این درخواست شکست بخورد، پیام ارسال‌شده حذف نمی‌شود.
      _loadMessages(silent: true);
    } catch (e) {
      _setMessageFailed(
        localId,
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  void _setMessageFailed(
    String localId,
    String error,
  ) {
    if (!mounted) return;

    final index = _messages.indexWhere(
      (message) => message['local_id'] == localId,
    );

    if (index == -1) return;

    setState(() {
      _messages[index]['status'] = 'failed';
      _messages[index]['time'] = 'ارسال ناموفق';
      _messages[index]['error'] = error;
    });

    _saveLocalMessages();
  }

  Future<void> _retryMessage(
    Map<String, dynamic> message,
  ) async {
    final localId = message['local_id']?.toString();

    if (localId == null || localId.isEmpty) {
      _showError(
        'شناسه محلی این پیام موجود نیست و امکان تلاش مجدد وجود ندارد.',
      );
      return;
    }

    if (message['status'] == 'sending') return;

    // همان شناسه قبلی استفاده می‌شود.
    // بنابراین سرور در صورت پشتیبانی از شناسه یکتا
    // می‌تواند درخواست تکراری را تشخیص دهد.
    await _transmitMessage(localId);
  }

  // ---------------- UI HELPERS ----------------

  void _showError(String error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  Widget _buildMessageStatus(
    Map<String, dynamic> message,
    bool isMe,
  ) {
    final status = message['status']?.toString();

    if (!isMe) return const SizedBox.shrink();

    if (status == 'sending') {
      return const SizedBox(
        width: 13,
        height: 13,
        child: CircularProgressIndicator(
          strokeWidth: 1.5,
          color: Colors.white70,
        ),
      );
    }

    if (status == 'failed') {
      return const Icon(
        Icons.error_outline_rounded,
        size: 17,
        color: Colors.white,
      );
    }

    if (status == 'sent') {
      return const Icon(
        Icons.done_all_rounded,
        size: 16,
        color: Colors.white,
      );
    }

    return const Icon(
      Icons.check_rounded,
      size: 16,
      color: Colors.white70,
    );
  }

  Widget _buildMessage(
    Map<String, dynamic> message,
    bool isDark,
  ) {
    final isMe =
        message['sender_id']?.toString() ==
            _currentUserId.toString();

    final status = message['status']?.toString();

    final isFailed = isMe && status == 'failed';
    final isSending = isMe && status == 'sending';

    final text = _messageText(message);

    final time = message['time']?.toString() ?? '';

    final error = message['error']?.toString();

    return Align(
      alignment:
          isMe ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.80,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 11,
        ),
        decoration: BoxDecoration(
          gradient: isMe && !isFailed
              ? AppColors.neonGradient
              : null,
          color: isFailed
              ? Colors.redAccent.shade700
              : isMe
                  ? null
                  : isDark
                      ? AppColors.surface
                      : Colors.grey.shade200,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(19),
            topRight: const Radius.circular(19),
            bottomLeft:
                isMe ? Radius.zero : const Radius.circular(19),
            bottomRight:
                isMe ? const Radius.circular(19) : Radius.zero,
          ),
          border: isFailed
              ? Border.all(
                  color: Colors.redAccent.shade100,
                  width: 1,
                )
              : null,
          boxShadow: isMe && !isFailed
              ? [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                text,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  color: isMe
                      ? Colors.white
                      : isDark
                          ? Colors.white
                          : Colors.black87,
                  fontSize: 15,
                  height: 1.6,
                ),
              ),
            ),
            const SizedBox(height: 7),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: TextStyle(
                    color: isMe
                        ? Colors.white70
                        : Colors.grey,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(width: 6),
                _buildMessageStatus(message, isMe),
              ],
            ),
            if (isFailed) ...[
              const SizedBox(height: 9),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.white,
                          size: 15,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'پیام ارسال نشد',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    if (error != null && error.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        error,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          height: 1.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 7),
                    TextButton.icon(
                      onPressed: () => _retryMessage(message),
                      icon: const Icon(
                        Icons.refresh_rounded,
                        size: 17,
                        color: Colors.white,
                      ),
                      label: const Text(
                        'تلاش مجدد',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor:
                            Colors.white.withOpacity(0.15),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (isSending)
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: Text(
                  'در حال ارسال پیام...',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                  ),
                ),
              ),
          ],
        ),
      ),
    ).animate().fadeIn(
          duration: 200.ms,
        );
  }

  // ---------------- BUILD ----------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark =
        theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor:
            theme.colorScheme.surface.withOpacity(0.85),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_rounded,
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
                fontSize: 16,
              ),
            ),
            const Text(
              'گفت‌وگوی خصوصی',
              style: TextStyle(
                color: AppColors.secondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => _loadMessages(),
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppColors.secondary,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_syncError != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.orange.withOpacity(0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.cloud_off_rounded,
                    color: Colors.orange,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'همگام‌سازی با سرور انجام نشد: $_syncError',
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                        color: Colors.orange,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _loadMessages(),
                    icon: const Icon(
                      Icons.refresh,
                      color: Colors.orange,
                      size: 19,
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primary,
                    ),
                  )
                : _messages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 65,
                              color: Colors.grey.withOpacity(0.6),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'هنوز پیامی وجود ندارد',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 5),
                            const Text(
                              'اولین پیام را ارسال کنید',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(
                          14,
                          16,
                          14,
                          20,
                        ),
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
            padding: const EdgeInsets.fromLTRB(
              10,
              10,
              10,
              10,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                top: BorderSide(
                  color: Colors.white.withOpacity(0.08),
                ),
              ),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      minLines: 1,
                      maxLines: 5,
                      textDirection: TextDirection.rtl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontSize: 14,
                      ),
                      decoration: InputDecoration(
                        hintText: 'پیام خود را بنویسید...',
                        hintStyle: const TextStyle(
                          color: Colors.grey,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor:
                            theme.scaffoldBackgroundColor,
                        contentPadding:
                            const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 13,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  GestureDetector(
                    onTap: _sendMessage,
                    child: Container(
                      width: 49,
                      height: 49,
                      decoration: const BoxDecoration(
                        gradient: AppColors.neonGradient,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 23,
                      ),
                    ).animate().scale(),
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
