
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = 'https://mrpingo.ir/api';
  static const Duration _timeout = Duration(seconds: 20);

  static Future<Map<String, String>> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');

    return {
      'Content-Type': 'application/json; charset=UTF-8',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty)
        'Authorization': 'Bearer $token',
    };
  }

  static dynamic _decode(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  static String _errorMessage(dynamic data, int statusCode) {
    if (data is Map) {
      final message = data['message'] ??
          data['error'] ??
          data['detail'];

      if (message != null && message.toString().trim().isNotEmpty) {
        return message.toString();
      }
    }

    switch (statusCode) {
      case 400:
        return 'اطلاعات ارسالی معتبر نیست.';
      case 401:
        return 'نشست شما منقضی شده است. دوباره وارد شوید.';
      case 403:
        return 'اجازه انجام این عملیات را ندارید.';
      case 404:
        return 'آدرس یا اطلاعات موردنظر پیدا نشد.';
      case 422:
        return 'اطلاعات پیام قابل قبول نیست.';
      case 429:
        return 'تعداد درخواست‌ها زیاد است. کمی بعد دوباره تلاش کنید.';
      case 500:
      case 502:
      case 503:
      case 504:
        return 'سرور موقتاً با مشکل مواجه شده است.';
      default:
        return 'خطا در ارتباط با سرور (کد $statusCode)';
    }
  }

  static String _networkError(Object error) {
    final value = error.toString();

    if (value.contains('SocketException') ||
        value.contains('Failed host lookup') ||
        value.contains('Network is unreachable')) {
      return 'اتصال به اینترنت یا سرور برقرار نیست.';
    }

    if (value.contains('TimeoutException')) {
      return 'زمان انتظار برای پاسخ سرور تمام شد.';
    }

    if (value.contains('HandshakeException') ||
        value.contains('CERTIFICATE_VERIFY_FAILED')) {
      return 'ارتباط امن با سرور برقرار نشد.';
    }

    return value.replaceFirst('Exception: ', '');
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return {};
  }

  static List<Map<String, dynamic>> _extractList(dynamic data) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    if (data is! Map) return [];

    final map = _asMap(data);

    for (final key in [
      'messages',
      'conversations',
      'results',
      'data',
    ]) {
      final value = map[key];

      if (value is List) {
        return value
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }

      if (value is Map) {
        final nested = _extractList(value);
        if (nested.isNotEmpty) return nested;
      }
    }

    return [];
  }

  static Map<String, dynamic> _extractObject(dynamic data) {
    if (data is! Map) return {};

    final map = _asMap(data);

    if (map['user'] is Map) {
      return _asMap(map['user']);
    }

    if (map['data'] is Map) {
      final nested = _asMap(map['data']);

      if (nested['user'] is Map) {
        return _asMap(nested['user']);
      }

      return nested;
    }

    return map;
  }

  // ---------------- AUTH ----------------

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

      if (response.statusCode == 200) {
        final map = _asMap(data);
        final user = _extractObject(map);

        final token = map['token'] ??
            (map['data'] is Map ? map['data']['token'] : null);

        if (user.isEmpty || token == null) {
          throw Exception('پاسخ ورود از سرور معتبر نیست.');
        }

        await _saveUserData(token.toString(), user);
        return user;
      }

      throw Exception(_errorMessage(data, response.statusCode));
    } catch (e) {
      throw Exception(_networkError(e));
    }
  }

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

      if (response.statusCode == 200 ||
          response.statusCode == 201) {
        final map = _asMap(data);
        final user = _extractObject(map);

        final token = map['token'] ??
            (map['data'] is Map ? map['data']['token'] : null);

        if (user.isEmpty || token == null) {
          throw Exception('پاسخ ثبت‌نام از سرور معتبر نیست.');
        }

        await _saveUserData(token.toString(), user);
        return user;
      }

      throw Exception(_errorMessage(data, response.statusCode));
    } catch (e) {
      throw Exception(_networkError(e));
    }
  }

  static Future<void> _saveUserData(
    String token,
    Map<String, dynamic> user,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('auth_token', token);
    await prefs.setString('user_data', jsonEncode(user));
  }

  static Future<Map<String, dynamic>?> getSavedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('user_data');

    if (saved == null) return null;

    try {
      final decoded = jsonDecode(saved);
      return _asMap(decoded);
    } catch (_) {
      return null;
    }
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();

    // پیام‌های ذخیره‌شده چت را پاک نمی‌کنیم.
    await prefs.remove('auth_token');
    await prefs.remove('user_data');
  }

  // ---------------- CONVERSATIONS ----------------

  static Future<List<Map<String, dynamic>>> getConversations(
    int userId,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/conversations/$userId'),
            headers: await _getHeaders(),
          )
          .timeout(_timeout);

      final data = _decode(response);

      if (response.statusCode >= 200 &&
          response.statusCode < 300) {
        return _extractList(data);
      }

      throw Exception(_errorMessage(data, response.statusCode));
    } catch (e) {
      throw Exception(_networkError(e));
    }
  }

  // ---------------- SEARCH USER ----------------

  static Future<Map<String, dynamic>?> searchUser(
    String pingId,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '$baseUrl/search_user/${Uri.encodeComponent(pingId)}',
            ),
            headers: await _getHeaders(),
          )
          .timeout(_timeout);

      final data = _decode(response);

      if (response.statusCode == 404) return null;

      if (response.statusCode >= 200 &&
          response.statusCode < 300) {
        if (data is Map && data['success'] == false) {
          return null;
        }

        final user = _extractObject(data);
        return user.isEmpty ? null : user;
      }

      throw Exception(_errorMessage(data, response.statusCode));
    } catch (e) {
      throw Exception(_networkError(e));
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
            Uri.parse('$baseUrl/get_messages/$user1/$user2'),
            headers: await _getHeaders(),
          )
          .timeout(_timeout);

      final data = _decode(response);

      if (response.statusCode >= 200 &&
          response.statusCode < 300) {
        if (data is Map && data['success'] == false) {
          throw Exception(
            data['message']?.toString() ??
                'دریافت پیام‌ها ناموفق بود.',
          );
        }

        return _extractList(data);
      }

      throw Exception(_errorMessage(data, response.statusCode));
    } catch (e) {
      throw Exception(_networkError(e));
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
      final response = await http
          .post(
            Uri.parse('$baseUrl/send_message'),
            headers: await _getHeaders(),
            body: jsonEncode({
              'sender_id': senderId,
              'receiver_id': receiverId,
              'text': text,
              if (clientMessageId != null)
                'client_message_id': clientMessageId,
            }),
          )
          .timeout(_timeout);

      final data = _decode(response);

      if (response.statusCode >= 200 &&
          response.statusCode < 300) {
        if (data is Map && data['success'] == false) {
          throw Exception(
            data['message']?.toString() ??
                'سرور ارسال پیام را تأیید نکرد.',
          );
        }

        final result = _extractObject(data);

        return {
          ...result,
          'sender_id': result['sender_id'] ?? senderId,
          'receiver_id': result['receiver_id'] ?? receiverId,
          'text': result['text'] ?? text,
          if (clientMessageId != null)
            'client_message_id':
                result['client_message_id'] ?? clientMessageId,
        };
      }

      throw Exception(_errorMessage(data, response.statusCode));
    } catch (e) {
      throw Exception(_networkError(e));
    }
  }
}
