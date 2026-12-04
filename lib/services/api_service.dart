import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = 'https://mrpingo.ir/api';
  static const Duration _timeout = Duration(seconds: 15);

  static Map<String, String> get _headers => {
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

  static List<dynamic> _asList(dynamic data, List<String> possibleKeys) {
    if (data is List) return data;
    if (data is Map) {
      for (final key in possibleKeys) {
        final value = data[key];
        if (value is List) return value;
      }
    }
    throw const FormatException('ساختار اطلاعات دریافتی معتبر نیست');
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

  static Future<Map<String, dynamic>> login(String username, String password) async {
    final response = await http.post(Uri.parse('$baseUrl/login'), headers: _headers, body: jsonEncode({'username': username, 'password': password})).timeout(_timeout);
    if (response.statusCode != 200) {
      throw Exception(_errorMessage(response, 'نام کاربری یا رمز عبور اشتباه است'));
    }
    final data = _asMap(_decode(response.body));
    final user = _asMap(data['user']);
    await _saveUserData(user);
    return user;
  }

  static Future<Map<String, dynamic>> register(String username, String password, String displayName) async {
    final response = await http.post(Uri.parse('$baseUrl/register'), headers: _headers, body: jsonEncode({'username': username, 'password': password, 'displayName': displayName})).timeout(_timeout);
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(_errorMessage(response, 'خطا در ثبت‌نام'));
    }
    final data = _asMap(_decode(response.body));
    final user = _asMap(data['user']);
    await _saveUserData(user);
    return user;
  }

  static Future<Map<String, dynamic>?> sendMessage(int senderId, int receiverId, String text, {String? clientMessageId}) async {
    try {
      final body = <String, dynamic>{'sender_id': senderId, 'receiver_id': receiverId, 'text': text};
      if (clientMessageId != null) body['client_message_id'] = clientMessageId;
      
      final response = await http.post(Uri.parse('$baseUrl/send_message'), headers: _headers, body: jsonEncode(body)).timeout(_timeout);
      
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(_errorMessage(response, 'خطا در ارسال پیام'));
      }
      
      final data = _decode(response.body);
      if (data is Map && data['message'] is Map) {
        return Map<String, dynamic>.from(data['message']);
      }
      return {'sender_id': senderId, 'receiver_id': receiverId, 'text': text, 'time': 'الان'};
    } on SocketException {
      throw Exception('اینترنت گوشی خود را بررسی کنید');
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  static Future<List<dynamic>> getMessages(int user1, int user2) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/get_messages/$user1/$user2'), headers: _headers).timeout(_timeout);
      if (response.statusCode != 200) {
        throw Exception(_errorMessage(response, 'خطا در دریافت پیام‌ها'));
      }
      return _asList(_decode(response.body), ['messages', 'data']);
    } on SocketException {
      throw Exception('اتصال به سرور برقرار نشد');
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  static Future<List<dynamic>> getConversations(int userId) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/conversations/$userId'), headers: _headers).timeout(_timeout);
      if (response.statusCode != 200) {
        throw Exception(_errorMessage(response, 'خطا در دریافت گفتگوها'));
      }
      return _asList(_decode(response.body), ['conversations', 'data']);
    } on SocketException {
      throw Exception('اتصال به سرور برقرار نشد');
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  static Future<Map<String, dynamic>?> searchUser(String pingId) async {
    final response = await http.get(Uri.parse('$baseUrl/search_user/${Uri.encodeComponent(pingId.trim())}'), headers: _headers).timeout(_timeout);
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