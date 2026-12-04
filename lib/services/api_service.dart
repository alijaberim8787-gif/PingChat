import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = 'https://mrpingo.ir/api';
  static const Duration _timeout = Duration(seconds: 20);

  static Map<String, String> get _headers => const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  static dynamic _decode(String body) {
    if (body.trim().isEmpty) return null;
    try {
      return jsonDecode(body);
    } on FormatException {
      throw const FormatException('پاسخ سرور قابل خواندن نیست');
    }
  }

  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('ساختار پاسخ سرور معتبر نیست');
  }

  static List<dynamic> _extractList(dynamic data, {int depth = 0}) {
    if (data is List) return data;
    if (data is Map && depth < 4) {
      for (final key in const ['messages', 'data', 'results']) {
        if (data[key] is List) return data[key] as List<dynamic>;
      }
      for (final key in const ['data', 'result']) {
        if (data[key] is Map) {
          final nested = _extractList(data[key], depth: depth + 1);
          if (nested.isNotEmpty || (data[key] as Map).containsKey('messages')) {
            return nested;
          }
        }
      }
    }
    throw const FormatException('ساختار پیام‌های دریافتی معتبر نیست');
  }

  static Map<String, dynamic> _normalizeMessage(dynamic value) {
    final message = _asMap(value);
    final normalized = Map<String, dynamic>.from(message);
    normalized['sender_id'] ??= message['senderId'] ?? message['from_id'] ?? message['fromId'];
    normalized['receiver_id'] ??= message['receiverId'] ?? message['recipient_id'] ?? message['to_id'] ?? message['toId'];
    normalized['text'] ??= message['content'] ?? message['body'] ?? message['message_text'];
    normalized['time'] ??= message['created_at'] ?? message['timestamp'] ?? message['sent_at'] ?? '';
    normalized['id'] ??= message['message_id'] ?? message['messageId'];
    normalized['client_message_id'] ??= message['clientMessageId'];
    return normalized;
  }

  static dynamic _extractMessage(dynamic data, {int depth = 0}) {
    if (data is List) {
      return data.isEmpty ? null : _extractMessage(data.first, depth: depth + 1);
    }
    if (data is Map && depth < 4) {
      for (final key in const ['message', 'data', 'result']) {
        final nested = data[key];
        if (nested is Map || nested is List) {
          final extracted = _extractMessage(nested, depth: depth + 1);
          if (extracted != null) return extracted;
        }
      }
      if (data.containsKey('text') || data.containsKey('content') || data.containsKey('body')) {
        return data;
      }
    }
    return null;
  }

  static String _errorMessage(http.Response response, String defaultMessage) {
    try {
      final data = _decode(response.body);
      if (data is Map) {
        final message = data['message'] ?? data['error'] ?? data['detail'];
        if (message != null && message.toString().trim().isNotEmpty) {
          return message.toString();
        }
      }
    } catch (_) {}
    return '$defaultMessage (کد ${response.statusCode})';
  }

  static String _networkError(Object error) {
    if (error is SocketException || error is http.ClientException) {
      return 'اتصال به اینترنت یا سرور برقرار نشد';
    }
    if (error is TimeoutException) return 'پاسخ سرور بیش از حد طول کشید؛ دوباره تلاش کنید';
    return error.toString().replaceFirst('Exception: ', '');
  }

  static Future<Map<String, dynamic>> login(String username, String password) async {
    final response = await http
        .post(Uri.parse('$baseUrl/login'), headers: _headers, body: jsonEncode({'username': username, 'password': password}))
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw Exception(_errorMessage(response, 'نام کاربری یا رمز عبور اشتباه است'));
    }
    final data = _asMap(_decode(response.body));
    final user = _asMap(data['user']);
    await _saveUserData(user);
    return user;
  }

  static Future<Map<String, dynamic>> register(String username, String password, String displayName) async {
    final response = await http
        .post(Uri.parse('$baseUrl/register'), headers: _headers, body: jsonEncode({'username': username, 'password': password, 'displayName': displayName}))
        .timeout(_timeout);
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(_errorMessage(response, 'خطا در ثبت‌نام'));
    }
    final data = _asMap(_decode(response.body));
    final user = _asMap(data['user']);
    await _saveUserData(user);
    return user;
  }

  static Future<Map<String, dynamic>> sendMessage(
    int senderId,
    int receiverId,
    String text, {
    String? clientMessageId,
  }) async {
    try {
      final body = <String, dynamic>{
        'sender_id': senderId,
        'receiver_id': receiverId,
        'text': text,
      };
      if (clientMessageId != null) body['client_message_id'] = clientMessageId;

      final response = await http
          .post(Uri.parse('$baseUrl/send_message'), headers: _headers, body: jsonEncode(body))
          .timeout(_timeout);
      if (response.statusCode != 200 && response.statusCode != 201 && response.statusCode != 202) {
        throw Exception(_errorMessage(response, 'خطا در ارسال پیام'));
      }

      final data = _decode(response.body);
      final saved = _extractMessage(data);
      return _normalizeMessage(saved ?? {
        ...body,
        'time': DateTime.now().toIso8601String(),
      });
    } catch (error) {
      throw Exception(_networkError(error));
    }
  }

  static Future<List<Map<String, dynamic>>> getMessages(int user1, int user2) async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/get_messages/$user1/$user2'), headers: _headers)
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw Exception(_errorMessage(response, 'خطا در دریافت پیام‌ها'));
      }
      final data = _decode(response.body);
      return _extractList(data).map(_normalizeMessage).toList(growable: false);
    } catch (error) {
      throw Exception(_networkError(error));
    }
  }

  static Future<List<dynamic>> getConversations(int userId) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/conversations/$userId'), headers: _headers).timeout(_timeout);
      if (response.statusCode != 200) {
        throw Exception(_errorMessage(response, 'خطا در دریافت گفتگوها'));
      }
      return _extractList(_decode(response.body));
    } catch (error) {
      throw Exception(_networkError(error));
    }
  }

  static Future<Map<String, dynamic>?> searchUser(String pingId) async {
    final response = await http
        .get(Uri.parse('$baseUrl/search_user/${Uri.encodeComponent(pingId.trim())}'), headers: _headers)
        .timeout(_timeout);
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw Exception(_errorMessage(response, 'خطا در جستجوی کاربر'));
    }
    final data = _asMap(_decode(response.body));
    return data['user'] is Map ? _asMap(data['user']) : data;
  }

  static Future<void> _saveUserData(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_data', jsonEncode(user));
  }

  static Future<Map<String, dynamic>?> getSavedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('user_data');
    if (saved == null || saved.isEmpty) return null;
    try {
      final decoded = jsonDecode(saved);
      if (decoded is Map) {
        final user = Map<String, dynamic>.from(decoded);
        if (user['id'] != null) return user;
      }
    } catch (_) {
      await prefs.remove('user_data');
    }
    return null;
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_data');
  }
}
