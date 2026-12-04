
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

  Timer? _pollingTimer;

  int _localMessageCounter = 0;

  int get _currentUserId {
    return int.tryParse(
          widget.currentUser['id']?.toString() ?? '',
        ) ??
        0;
  }

  @override
  void initState() {
    super.initState();

    _loadMessages();

    _pollingTimer = Timer.periodic(
      const Duration(seconds: 4),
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

  bool get _isNearBottom {
    if (!_scrollController.hasClients) {
      return true;
    }

    return _scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 100;
  }

  // ---------------- LOAD MESSAGES ----------------

  Future<void> _loadMessages({
    bool silent = false,
  }) async {
    if (_isFetching) return;

    _isFetching = true;

    try {
      final remoteMessages = await ApiService.getMessages(
        _currentUserId,
        widget.contactId,
      );

      if (!mounted) return;

      final localMessages = _messages.where((message) {
        return message is Map &&
            message['local_id'] != null;
      }).toList();

      final merged = <dynamic>[];

      for (final message in remoteMessages) {
        merged.add(message);
      }

      for (final local in localMessages) {
        final localId = local['local_id']?.toString();

        final alreadyExists = merged.any((remote) {
          if (remote is! Map) return false;

          return remote['client_message_id']?.toString() ==
                  localId ||
              remote['id']?.toString() == localId;
        });

        if (!alreadyExists) {
          merged.add(local);
        }
      }

      setState(() {
        _messages = merged;
        _isLoading = false;
      });

      if (_isNearBottom || !silent) {
        _scrollToBottom();
      }
    } catch (e) {
      if (!mounted) return;

      if (!silent) {
        setState(() {
          _isLoading = false;
        });

        _showMessage(
          e.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      _isFetching = false;
    }
  }

  // ---------------- SEND MESSAGE ----------------

  Future<void> _sendMessage() async {
    if (_isSending) return;

    final text = _msgController.text.trim();

    if (text.isEmpty) return;

    if (_currentUserId <= 0 || widget.contactId <= 0) {
      _showMessage('شناسه کاربر معتبر نیست');
      return;
    }

    final localId =
        'local_${DateTime.now().microsecondsSinceEpoch}_${_localMessageCounter++}';

    final localMessage = <String, dynamic>{
      'local_id': localId,
      'client_message_id': localId,
      'sender_id': _currentUserId,
      'receiver_id': widget.contactId,
      'text': text,
      'time': 'در حال ارسال',
      'status': 'sending',
    };

    setState(() {
      _isSending = true;
      _messages.add(localMessage);
    });

    _msgController.clear();

    _scrollToBottom();

    try {
      // ارسال شناسه فرستنده و گیرنده به API
      final saved = await ApiService.sendMessage(
        _currentUserId,
        widget.contactId,
        text,
        clientMessageId: localId,
      );

      if (!mounted) return;

      setState(() {
        final index = _messages.indexWhere(
          (message) =>
              message is Map &&
              message['local_id'] == localId,
        );

        if (index != -1) {
          _messages[index] = {
            ...localMessage,
            ...saved,
            'local_id': localId,
            'status': 'sent',
          };
        }
      });

      _loadMessages(silent: true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        final index = _messages.indexWhere(
          (message) =>
              message is Map &&
              message['local_id'] == localId,
        );

        if (index != -1) {
          _messages[index]['status'] = 'failed';
          _messages[index]['time'] = 'ارسال نشد';
        }
      });

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  // ---------------- RETRY MESSAGE ----------------

  Future<void> _retryMessage(
    Map<String, dynamic> message,
  ) async {
    final localId = message['local_id']?.toString();
    final text = message['text']?.toString() ?? '';

    if (localId == null || text.isEmpty) return;

    setState(() {
      message['status'] = 'sending';
      message['time'] = 'در حال ارسال';
    });

    try {
      final saved = await ApiService.sendMessage(
        _currentUserId,
        widget.contactId,
        text,
        clientMessageId: localId,
      );

      if (!mounted) return;

      setState(() {
        final index = _messages.indexWhere(
          (item) =>
              item is Map &&
              item['local_id'] == localId,
        );

        if (index != -1) {
          _messages[index] = {
            ...message,
            ...saved,
            'local_id': localId,
            'status': 'sent',
          };
        }
      });

      _loadMessages(silent: true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        message['status'] = 'failed';
        message['time'] = 'ارسال نشد';
      });

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  // ---------------- UI HELPERS ----------------

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.surface,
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

  // ---------------- BUILD ----------------

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,

      appBar: AppBar(
        backgroundColor:
            theme.colorScheme.surface.withOpacity(0.8),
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

            const Text(
              'گفتگو',
              style: TextStyle(
                color: AppColors.secondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),

      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppColors.primary,
              ),
            )
          : Column(
              children: [
                // ---------------- MESSAGE LIST ----------------

                Expanded(
                  child: _messages.isEmpty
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
                            final msg = _messages[index];

                            final isMe =
                                msg['sender_id']?.toString() ==
                                _currentUserId.toString();

                            final status =
                                msg['status']?.toString();

                            final isFailed =
                                status == 'failed';

                            final isSending =
                                status == 'sending';

                            final messageText =
                                msg['text']?.toString() ?? '';

                            final messageTime =
                                msg['time']?.toString() ?? '';

                            return Align(
                              alignment: isMe
                                  ? Alignment.centerLeft
                                  : Alignment.centerRight,

                              child: Container(
                                margin: const EdgeInsets.only(
                                  bottom: 12,
                                ),

                                padding:
                                    const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),

                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(context)
                                              .size
                                              .width *
                                          0.78,
                                ),

                                decoration: BoxDecoration(
                                  gradient:
                                      isMe && !isFailed
                                          ? AppColors.neonGradient
                                          : null,

                                  color: isFailed
                                      ? Colors.redAccent
                                      : (isMe
                                          ? null
                                          : (isDark
                                              ? AppColors.surface
                                              : Colors.grey[300])),

                                  borderRadius:
                                      BorderRadius.only(
                                    topLeft:
                                        const Radius.circular(20),
                                    topRight:
                                        const Radius.circular(20),
                                    bottomLeft: isMe
                                        ? Radius.zero
                                        : const Radius.circular(20),
                                    bottomRight: isMe
                                        ? const Radius.circular(20)
                                        : Radius.zero,
                                  ),

                                  boxShadow:
                                      isMe && !isFailed
                                          ? [
                                              BoxShadow(
                                                color: AppColors
                                                    .primary
                                                    .withOpacity(0.3),
                                                blurRadius: 10,
                                                offset:
                                                    const Offset(0, 4),
                                              ),
                                            ]
                                          : null,
                                ),

                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.end,

                                  children: [
                                    Text(
                                      messageText,
                                      style: TextStyle(
                                        color: isMe || isFailed
                                            ? Colors.white
                                            : (isDark
                                                ? Colors.white
                                                : Colors.black),
                                        fontSize: 15,
                                      ),
                                    ),

                                    const SizedBox(height: 6),

                                    Row(
                                      mainAxisSize:
                                          MainAxisSize.min,

                                      children: [
                                        if (isFailed)
                                          TextButton(
                                            onPressed: () {
                                              _retryMessage(
                                                Map<String, dynamic>.from(
                                                  msg,
                                                ),
                                              );
                                            },
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets
                                                      .symmetric(
                                                horizontal: 4,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: const Text(
                                              'تلاش دوباره',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                              ),
                                            ),
                                          )
                                        else if (isSending)
                                          const Padding(
                                            padding:
                                                EdgeInsets.only(
                                              left: 5,
                                            ),
                                            child: SizedBox(
                                              width: 10,
                                              height: 10,
                                              child:
                                                  CircularProgressIndicator(
                                                strokeWidth: 1.5,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),

                                        Text(
                                          messageTime,
                                          style: TextStyle(
                                            color: isMe || isFailed
                                                ? Colors.white70
                                                : Colors.grey,
                                            fontSize: 10,
                                          ),
                                        ),

                                        if (isMe &&
                                            status == 'sent') ...[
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
                            )
                                .animate()
                                .fadeIn(duration: 250.ms)
                                .slideY(begin: 0.1);
                          },
                        ),
                ),

                // ---------------- MESSAGE INPUT ----------------

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),

                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withOpacity(0.1),
                      ),
                    ),
                  ),

                  child: SafeArea(
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _msgController,

                            style: TextStyle(
                              color: theme.colorScheme.onSurface,
                            ),

                            textInputAction: TextInputAction.send,

                            onSubmitted: (_) => _sendMessage(),

                            decoration: InputDecoration(
                              hintText: 'پیام خود را بنویسید...',
                              hintStyle: const TextStyle(
                                color: Colors.grey,
                              ),

                              border: InputBorder.none,
                              filled: true,

                              fillColor:
                                  theme.scaffoldBackgroundColor,

                              contentPadding:
                                  const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),

                              enabledBorder: OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),

                              focusedBorder: OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(24),
                                borderSide: const BorderSide(
                                  color: AppColors.primary,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(width: 8),

                        GestureDetector(
                          onTap: _sendMessage,

                          child: Container(
                            padding: const EdgeInsets.all(14),

                            decoration: const BoxDecoration(
                              gradient: AppColors.neonGradient,
                              shape: BoxShape.circle,
                            ),

                            child: _isSending
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child:
                                        CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.send_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  ),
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
