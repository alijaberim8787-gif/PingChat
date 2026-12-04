
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = 'https://mrpingo.ir/api';
  static const Duration _timeout = Duration(seconds: 20);

  // ---------------- HEADERS ----------------

  static Future<Map<String, String>> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty)
        'Authorization': 'Bearer $token',
    };
  }

  // ---------------- JSON HELPERS ----------------

  static dynamic _decode(http.Response response) {
    try {
      final body = utf8.decode(response.bodyBytes);

      if (body.trim().isEmpty) return null;

      return jsonDecode(body);
    } catch (_) {
      throw const FormatException(
        'پاسخ دریافتی از سرور معتبر نیست',
      );
    }
  }

  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw const FormatException(
      'ساختار اطلاعات دریافتی معتبر نیست',
    );
  }

  static String _errorMessage(
    http.Response response,
    String defaultMessage,
  ) {
    try {
      final data = _decode(response);

      if (data is Map) {
        final message =
            data['message'] ??
            data['error'] ??
            data['detail'];

        if (message != null && message.toString().isNotEmpty) {
          return message.toString();
        }
      }
    } catch (_) {}

    return '$defaultMessage (کد ${response.statusCode})';
  }

  static String _handleError(Object error) {
    if (error is SocketException ||
        error is http.ClientException) {
      return 'اتصال به اینترنت یا سرور برقرار نشد.';
    }

    if (error is TimeoutException) {
      return 'زمان درخواست به پایان رسید. دوباره تلاش کنید.';
    }

    return error.toString().replaceFirst('Exception: ', '');
  }

  static List<dynamic> _extractList(
    dynamic data, {
    int depth = 0,
  }) {
    if (data is List) {
      return data;
    }

    if (data is Map && depth < 5) {
      for (final key in const [
        'conversations',
        'messages',
        'data',
        'results',
      ]) {
        if (data[key] is List) {
          return data[key] as List<dynamic>;
        }
      }

      for (final key in const [
        'data',
        'result',
      ]) {
        if (data[key] is Map) {
          return _extractList(
            data[key],
            depth: depth + 1,
          );
        }
      }
    }

    throw const FormatException(
      'ساختار لیست دریافتی از سرور معتبر نیست',
    );
  }

  static Map<String, dynamic> _normalizeMessage(
    dynamic value,
  ) {
    final message = _asMap(value);
    final normalized = Map<String, dynamic>.from(message);

    normalized['sender_id'] ??=
        message['senderId'] ??
        message['from_id'] ??
        message['fromId'];

    normalized['receiver_id'] ??=
        message['receiverId'] ??
        message['recipient_id'] ??
        message['to_id'] ??
        message['toId'];

    normalized['text'] ??=
        message['content'] ??
        message['body'] ??
        message['message_text'];

    normalized['time'] ??=
        message['created_at'] ??
        message['timestamp'] ??
        message['sent_at'] ??
        '';

    normalized['id'] ??=
        message['message_id'] ??
        message['messageId'];

    normalized['client_message_id'] ??=
        message['clientMessageId'];

    return normalized;
  }

  static dynamic _extractMessage(
    dynamic data, {
    int depth = 0,
  }) {
    if (data is List) {
      if (data.isEmpty) return null;

      return _extractMessage(
        data.first,
        depth: depth + 1,
      );
    }

    if (data is Map && depth < 5) {
      for (final key in const [
        'message',
        'data',
        'result',
      ]) {
        final nested = data[key];

        if (nested is Map || nested is List) {
          final result = _extractMessage(
            nested,
            depth: depth + 1,
          );

          if (result != null) return result;
        }
      }

      if (data.containsKey('text') ||
          data.containsKey('content') ||
          data.containsKey('body')) {
        return data;
      }
    }

    return null;
  }

  // ---------------- LOGIN ----------------

  static Future<Map<String, dynamic>> login(
    String username,
    String password,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/login'),
            headers: await _getHeaders(),
            body: jsonEncode({
              'username': username,
              'password': password,
            }),
          )
          .timeout(_timeout);

      final data = _decode(response);

      if (response.statusCode != 200) {
        throw Exception(
          _errorMessage(response, 'خطا در ورود به حساب'),
        );
      }

      final result = _asMap(data);
      final user = _asMap(result['user']);

      await _saveUserData(
        result['token']?.toString(),
        user,
      );

      return user;
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  // ---------------- REGISTER ----------------

  static Future<Map<String, dynamic>> register(
    String username,
    String password,
    String displayName,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/register'),
            headers: await _getHeaders(),
            body: jsonEncode({
              'username': username,
              'password': password,
              'displayName': displayName,
            }),
          )
          .timeout(_timeout);

      final data = _decode(response);

      if (response.statusCode != 200 &&
          response.statusCode != 201) {
        throw Exception(
          _errorMessage(response, 'خطا در ثبت‌نام'),
        );
      }

      final result = _asMap(data);
      final user = _asMap(result['user']);

      await _saveUserData(
        result['token']?.toString(),
        user,
      );

      return user;
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  // ---------------- SAVE USER ----------------

  static Future<void> _saveUserData(
    String? token,
    Map<String, dynamic> user,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    if (token != null && token.isNotEmpty) {
      await prefs.setString('auth_token', token);
    }

    await prefs.setString(
      'user_data',
      jsonEncode(user),
    );
  }

  // ---------------- GET SAVED USER ----------------

  static Future<Map<String, dynamic>?> getSavedUser() async {
    final prefs = await SharedPreferences.getInstance();

    final saved = prefs.getString('user_data');

    if (saved == null || saved.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(saved);

      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }

      return null;
    } catch (_) {
      await prefs.remove('user_data');
      return null;
    }
  }

  // ---------------- GET CONVERSATIONS ----------------

  static Future<List<dynamic>> getConversations(
    int userId,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/conversations/$userId'),
            headers: await _getHeaders(),
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        throw Exception(
          _errorMessage(
            response,
            'خطا در دریافت گفتگوها',
          ),
        );
      }

      final data = _decode(response);

      return _extractList(data);
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  // ---------------- SEARCH USER ----------------

  static Future<Map<String, dynamic>?> searchUser(
    String pingId,
  ) async {
    try {
      final id = pingId.trim();

      if (id.isEmpty) return null;

      final response = await http
          .get(
            Uri.parse(
              '$baseUrl/search_user/${Uri.encodeComponent(id)}',
            ),
            headers: await _getHeaders(),
          )
          .timeout(_timeout);

      if (response.statusCode == 404) {
        return null;
      }

      if (response.statusCode != 200) {
        throw Exception(
          _errorMessage(
            response,
            'خطا در جستجوی کاربر',
          ),
        );
      }

      final data = _asMap(_decode(response));

      if (data['user'] is Map) {
        return _asMap(data['user']);
      }

      return data;
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  // ---------------- GET MESSAGES ----------------

  static Future<List<Map<String, dynamic>>> getMessages(
    int user1,
    int user2,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '$baseUrl/get_messages/$user1/$user2',
            ),
            headers: await _getHeaders(),
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        throw Exception(
          _errorMessage(
            response,
            'خطا در دریافت پیام‌ها',
          ),
        );
      }

      final data = _decode(response);

      final messages = _extractList(data);

      return messages
          .map(_normalizeMessage)
          .toList(growable: true);
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  // ---------------- SEND MESSAGE ----------------

  static Future<Map<String, dynamic>> sendMessage(
    int senderId,
    int receiverId,
    String text, {
    String? clientMessageId,
  }) async {
    try {
      final messageText = text.trim();

      if (messageText.isEmpty) {
        throw Exception('متن پیام نمی‌تواند خالی باشد');
      }

      final body = <String, dynamic>{
        'sender_id': senderId,
        'receiver_id': receiverId,
        'text': messageText,
      };

      if (clientMessageId != null) {
        body['client_message_id'] = clientMessageId;
      }

      final response = await http
          .post(
            Uri.parse('$baseUrl/send_message'),
            headers: await _getHeaders(),
            body: jsonEncode(body),
          )
          .timeout(_timeout);

      if (response.statusCode != 200 &&
          response.statusCode != 201 &&
          response.statusCode != 202) {
        throw Exception(
          _errorMessage(
            response,
            'خطا در ارسال پیام',
          ),
        );
      }

      final data = _decode(response);
      final saved = _extractMessage(data);

      if (saved != null) {
        return _normalizeMessage(saved);
      }

      return _normalizeMessage({
        ...body,
        'time': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  // ---------------- LOGOUT ----------------

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('auth_token');
    await prefs.remove('user_data');
  }
}
