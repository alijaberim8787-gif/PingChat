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
  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  bool _isFetching = false;
  bool _refreshQueued = false;
  Timer? _pollingTimer;
  int _localMessageCounter = 0;

  int get _currentUserId => int.tryParse(widget.currentUser['id'].toString()) ?? 0;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _pollingTimer = Timer.periodic(const Duration(seconds: 4), (_) => _loadMessages(silent: true));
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

      final localMessages = _messages.where((message) {
        if (message['local_id'] == null) return false;
        final created = DateTime.tryParse(message['_local_created_at']?.toString() ?? '');
        final isRecent = created == null || DateTime.now().difference(created) < const Duration(minutes: 3);
        return isRecent && !remoteMessages.any((remote) => _matchesRemote(message, remote));
      }).toList();

      setState(() {
        _messages = [...remoteMessages, ...localMessages];
        _isLoading = false;
      });
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      if (!silent) {
        setState(() => _isLoading = false);
        _showMessage(error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      _isFetching = false;
      if (_refreshQueued && mounted) {
        _refreshQueued = false;
        unawaited(_loadMessages(silent: true));
      }
    }
  }

  bool _matchesRemote(Map<String, dynamic> local, Map<String, dynamic> remote) {
    final localId = local['local_id']?.toString();
    if (localId != null &&
        (remote['client_message_id']?.toString() == localId || remote['id']?.toString() == localId)) {
      return true;
    }

    final sameText = remote['text']?.toString() == local['text']?.toString();
    final sameSender = remote['sender_id']?.toString() == local['sender_id']?.toString();
    final sameReceiver = remote['receiver_id']?.toString() == local['receiver_id']?.toString();
    if (!sameText || !sameSender || !sameReceiver) return false;

    final localTime = DateTime.tryParse(local['_local_created_at']?.toString() ?? '');
    final remoteTime = DateTime.tryParse(
      (remote['created_at'] ?? remote['timestamp'] ?? remote['time'])?.toString() ?? '',
    );
    return localTime != null && remoteTime != null &&
        localTime.difference(remoteTime).abs() < const Duration(minutes: 3);
  }

  Future<void> _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || _currentUserId <= 0) return;

    final localId = 'local_${DateTime.now().microsecondsSinceEpoch}_${_localMessageCounter++}';
    final localMessage = <String, dynamic>{
      'local_id': localId,
      'client_message_id': localId,
      'sender_id': _currentUserId,
      'receiver_id': widget.contactId,
      'text': text,
      'time': 'در حال ارسال',
      'status': 'sending',
      '_local_created_at': DateTime.now().toIso8601String(),
    };

    setState(() => _messages.add(localMessage));
    _msgController.clear();
    _scrollToBottom();
    await _transmitMessage(localId, text);
  }

  Future<void> _transmitMessage(String localId, String text) async {
    _updateLocalMessage(localId, (message) => message['status'] = 'sending');
    try {
      final saved = await ApiService.sendMessage(
        _currentUserId,
        widget.contactId,
        text,
        clientMessageId: localId,
      );
      if (!mounted) return;

      setState(() {
        final index = _messages.indexWhere((message) => message['local_id'] == localId);
        if (index != -1) {
          _messages[index] = {
            ..._messages[index],
            ...saved,
            'local_id': localId,
            'client_message_id': saved['client_message_id'] ?? localId,
            'status': 'sent',
            '_local_created_at': _messages[index]['_local_created_at'],
          };
        }
      });
      _loadMessages(silent: true);
    } catch (error) {
      if (!mounted) return;
      _updateLocalMessage(localId, (message) {
        message['status'] = 'failed';
        message['time'] = 'ارسال ناموفق';
      });
      _showMessage(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _updateLocalMessage(String localId, void Function(Map<String, dynamic>) update) {
    if (!mounted) return;
    setState(() {
      final index = _messages.indexWhere((message) => message['local_id'] == localId);
      if (index != -1) update(_messages[index]);
    });
  }

  void _retryMessage(Map<String, dynamic> message) {
    final localId = message['local_id']?.toString();
    final text = message['text']?.toString() ?? '';
    if (localId == null || text.isEmpty) return;
    _transmitMessage(localId, text);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
            Text(widget.contactName, style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.bold)),
            if (widget.contactId == _currentUserId)
              const Text('فقط خودتان این پیام‌ها را می‌بینید', style: TextStyle(color: Colors.grey, fontSize: 12))
            else
              const Text('گفتگو', style: TextStyle(color: AppColors.primary, fontSize: 12)),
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
                            final message = _messages[index];
                            final isMe = message['sender_id']?.toString() == _currentUserId.toString();
                            final status = message['status']?.toString();
                            final isFailed = status == 'failed';
                            final time = message['time']?.toString() ?? '';

                            return Align(
                              alignment: isMe ? Alignment.centerLeft : Alignment.centerRight,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                                decoration: BoxDecoration(
                                  gradient: isMe ? const LinearGradient(colors: [AppColors.primary, AppColors.secondary]) : null,
                                  color: isMe ? null : (isDark ? AppColors.surface : Colors.grey[300]),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(16),
                                    topRight: const Radius.circular(16),
                                    bottomLeft: isMe ? Radius.zero : const Radius.circular(16),
                                    bottomRight: isMe ? const Radius.circular(16) : Radius.zero,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      message['text']?.toString() ?? '',
                                      style: TextStyle(color: isMe ? Colors.white : (isDark ? Colors.white : Colors.black), fontSize: 15),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (isFailed)
                                          TextButton(
                                            onPressed: () => _retryMessage(message),
                                            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                                            child: const Text('تلاش دوباره', style: TextStyle(color: Colors.white, fontSize: 10)),
                                          )
                                        else if (status == 'sending')
                                          const Padding(
                                            padding: EdgeInsets.only(left: 5),
                                            child: SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 1.5, color: Colors.white)),
                                          ),
                                        Text(time, style: TextStyle(color: isMe ? Colors.white70 : Colors.grey, fontSize: 10)),
                                        if (isMe && status == 'sent') ...[
                                          const SizedBox(width: 4),
                                          const Icon(Icons.done, size: 14, color: Colors.white70),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.12);
                          },
                        ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: theme.colorScheme.surface,
                  child: SafeArea(
                    child: Row(
                      children: [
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
                              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: _sendMessage,
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.primary, AppColors.secondary]), shape: BoxShape.circle),
                            child: const Icon(Icons.send_rounded, color: Colors.white, size: 24),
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
