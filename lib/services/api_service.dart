
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = 'https://mrpingo.ir/api';
  static const Duration _timeout = Duration(seconds: 20);

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  // تبدیل پاسخ JSON به داده
  static dynamic _decode(String body) {
    if (body.trim().isEmpty) return null;

    try {
      return jsonDecode(body);
    } on FormatException {
      throw const FormatException('پاسخ سرور قابل خواندن نیست');
    }
  }

  // تبدیل داده به Map
  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw const FormatException('ساختار پاسخ سرور معتبر نیست');
  }

  // استخراج لیست از پاسخ سرور
  static List<dynamic> _asList(
    dynamic data,
    List<String> possibleKeys,
  ) {
    if (data is List) return data;

    if (data is Map) {
      for (final key in possibleKeys) {
        final value = data[key];

        if (value is List) {
          return value;
        }
      }
    }

    throw const FormatException(
      'ساختار اطلاعات دریافتی از سرور معتبر نیست',
    );
  }

  // دریافت پیام خطای سرور
  static String _errorMessage(
    http.Response response,
    String defaultMessage,
  ) {
    try {
      final data = _decode(response.body);

      if (data is Map) {
        final message = data['message'] ??
            data['error'] ??
            data['detail'];

        if (message != null && message.toString().trim().isNotEmpty) {
          return message.toString();
        }
      }
    } catch (_) {
      // در صورت غیرقابل‌خواندن بودن پاسخ، پیام پیش‌فرض نمایش داده می‌شود.
    }

    return '$defaultMessage (کد ${response.statusCode})';
  }

  // ورود کاربر
  static Future<Map<String, dynamic>> login(
    String username,
    String password,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/login'),
          headers: _headers,
          body: jsonEncode({
            'username': username,
            'password': password,
          }),
        )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception(
        _errorMessage(response, 'نام کاربری یا رمز عبور اشتباه است'),
      );
    }

    final data = _asMap(_decode(response.body));
    final user = _asMap(data['user']);

    if (user['id'] == null) {
      throw Exception('اطلاعات حساب کاربری از سرور دریافت نشد');
    }

    await _saveUserData(user);
    return user;
  }

  // ثبت‌نام کاربر
  static Future<Map<String, dynamic>> register(
    String username,
    String password,
    String displayName,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/register'),
          headers: _headers,
          body: jsonEncode({
            'username': username,
            'password': password,
            'displayName': displayName,
          }),
        )
        .timeout(_timeout);

    if (response.statusCode != 200 &&
        response.statusCode != 201) {
      throw Exception(
        _errorMessage(response, 'خطا در ثبت‌نام'),
      );
    }

    final data = _asMap(_decode(response.body));
    final user = _asMap(data['user']);

    if (user['id'] == null) {
      throw Exception('اطلاعات حساب کاربری دریافت نشد');
    }

    await _saveUserData(user);
    return user;
  }

  // ارسال پیام
  static Future<bool> sendMessage(
    int senderId,
    int receiverId,
    String text,
  ) async {
    if (text.trim().isEmpty) {
      return false;
    }

    final response = await http
        .post(
          Uri.parse('$baseUrl/send_message'),
          headers: _headers,
          body: jsonEncode({
            'sender_id': senderId,
            'receiver_id': receiverId,
            'text': text,
          }),
        )
        .timeout(_timeout);

    if (response.statusCode != 200 &&
        response.statusCode != 201) {
      return false;
    }

    if (response.body.trim().isNotEmpty) {
      try {
        final data = _decode(response.body);

        if (data is Map) {
          if (data['success'] == false ||
              data['ok'] == false ||
              data['status'] == 'error') {
            return false;
          }
        }
      } catch (_) {
        // بعضی پاسخ‌های موفق سرور ممکن است JSON نباشند.
      }
    }

    return true;
  }

  // دریافت پیام‌های بین دو کاربر
  static Future<List<dynamic>> getMessages(
    int user1,
    int user2,
  ) async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/get_messages/$user1/$user2'),
          headers: _headers,
        )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception(
        _errorMessage(response, 'خطا در دریافت پیام‌ها'),
      );
    }

    final data = _decode(response.body);

    return _asList(
      data,
      ['messages', 'data'],
    );
  }

  // دریافت فهرست گفتگوها
  static Future<List<dynamic>> getConversations(
    int userId,
  ) async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/conversations/$userId'),
          headers: _headers,
        )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception(
        _errorMessage(response, 'خطا در دریافت گفتگوها'),
      );
    }

    final data = _decode(response.body);

    return _asList(
      data,
      ['conversations', 'chats', 'data'],
    );
  }

  // جستجوی کاربر با Ping ID
  static Future<Map<String, dynamic>?> searchUser(
    String pingId,
  ) async {
    final encodedId = Uri.encodeComponent(pingId.trim());

    final response = await http
        .get(
          Uri.parse('$baseUrl/search_user/$encodedId'),
          headers: _headers,
        )
        .timeout(_timeout);

    if (response.statusCode == 404) {
      return null;
    }

    if (response.statusCode != 200) {
      throw Exception(
        _errorMessage(response, 'خطا در جستجوی کاربر'),
      );
    }

    final data = _asMap(_decode(response.body));

    // اگر سرور کاربر را داخل کلید user برگرداند،
    // همان اطلاعات کاربر استخراج می‌شود.
    if (data['user'] is Map) {
      return _asMap(data['user']);
    }

    return data;
  }

  // ذخیره اطلاعات کاربر
  static Future<void> _saveUserData(
    Map<String, dynamic> user,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      'user_data',
      jsonEncode(user),
    );
  }

  // بازیابی کاربر ذخیره‌شده
  static Future<Map<String, dynamic>?> getSavedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('user_data');

    if (saved == null || saved.isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(saved);

      if (decoded is Map) {
        final user = Map<String, dynamic>.from(decoded);

        if (user['id'] != null) {
          return user;
        }
      }
    } catch (_) {
      await prefs.remove('user_data');
    }

    return null;
  }

  // خروج از حساب
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('user_data');
  }
}
