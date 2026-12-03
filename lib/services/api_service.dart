
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = 'https://mrpingo.ir/api';
  static const Duration _timeout = Duration(seconds: 20);

  static dynamic _decode(String body) {
    if (body.trim().isEmpty) return null;
    return jsonDecode(body);
  }

  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('پاسخ سرور معتبر نیست');
  }

  static List<dynamic> _asList(dynamic data, List<String> possibleKeys) {
    if (data is List) return data;

    if (data is Map) {
      for (final key in possibleKeys) {
        if (data[key] is List) return data[key] as List;
      }
    }

    throw const FormatException('ساختار پیام‌های دریافتی معتبر نیست');
  }

  static Future<Map<String, dynamic>> login(
    String username,
    String password,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'username': username,
            'password': password,
          }),
        )
        .timeout(_timeout);

    final data = _asMap(_decode(response.body));

    if (response.statusCode == 200) {
      final user = _asMap(data['user']);
      await _saveUserData(user);
      return user;
    }

    throw Exception(data['message'] ?? 'نام کاربری یا رمز عبور اشتباه است');
  }

  static Future<Map<String, dynamic>> register(
    String username,
    String password,
    String displayName,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'username': username,
            'password': password,
            'displayName': displayName,
          }),
        )
        .timeout(_timeout);

    final data = _asMap(_decode(response.body));

    if (response.statusCode == 200 || response.statusCode == 201) {
      final user = _asMap(data['user']);
      await _saveUserData(user);
      return user;
    }

    throw Exception(data['message'] ?? 'خطا در ثبت‌نام');
  }

  static Future<bool> sendMessage(
    int senderId,
    int receiverId,
    String text,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/send_message'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'sender_id': senderId,
            'receiver_id': receiverId,
            'text': text,
          }),
        )
        .timeout(_timeout);

    if (response.statusCode != 200 && response.statusCode != 201) {
      return false;
    }

    if (response.body.trim().isNotEmpty) {
      try {
        final data = _decode(response.body);
        if (data is Map) {
          if (data['success'] == false || data['ok'] == false) {
            return false;
          }
        }
      } catch (_) {
        // پاسخ غیر JSON با کد موفق HTTP پذیرفته می‌شود.
      }
    }

    return true;
  }

  static Future<List<dynamic>> getMessages(
    int user1,
    int user2,
  ) async {
    final response = await http
        .get(Uri.parse('$baseUrl/get_messages/$user1/$user2'))
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception('خطا در دریافت پیام‌ها (${response.statusCode})');
    }

    return _asList(_decode(response.body), ['messages', 'data']);
  }

  static Future<List<dynamic>> getConversations(int userId) async {
    final response = await http
        .get(Uri.parse('$baseUrl/conversations/$userId'))
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw Exception('خطا در دریافت گفتگوها (${response.statusCode})');
    }

    return _asList(_decode(response.body), ['conversations', 'chats', 'data']);
  }

  static Future<Map<String, dynamic>?> searchUser(String pingId) async {
    final encodedId = Uri.encodeComponent(pingId);

    final response = await http
        .get(Uri.parse('$baseUrl/search_user/$encodedId'))
        .timeout(_timeout);

    if (response.statusCode == 404) return null;

    if (response.statusCode != 200) {
      throw Exception('خطا در جستجوی کاربر');
    }

    return _asMap(_decode(response.body));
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
      final data = jsonDecode(saved);
      if (data is Map) {
        final user = Map<String, dynamic>.from(data);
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
