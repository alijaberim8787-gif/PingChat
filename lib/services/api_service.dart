import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  // آدرس هاست شما
  static const String baseUrl = 'https://mrpingo.ir/api';

  static Future<Map<String, dynamic>> login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      ).timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        await _saveToken(data['token']);
        return data['user'];
      } else {
        throw Exception(data['message'] ?? 'نام کاربری یا رمز عبور اشتباه است');
      }
    } catch (e) {
      if (e.toString().contains('SocketException') || e.toString().contains('Failed host lookup')) {
        throw Exception('خطا در اتصال به سرور. لطفاً اینترنت یا DNS گوشی خود را بررسی کنید.');
      }
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  static Future<Map<String, dynamic>> register(String username, String password, String displayName) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password, 'displayName': displayName}),
      ).timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);
      if (response.statusCode == 201) {
        await _saveToken(data['token']);
        return data['user'];
      } else {
        throw Exception(data['message'] ?? 'این نام کاربری قبلا گرفته شده است');
      }
    } catch (e) {
      if (e.toString().contains('SocketException') || e.toString().contains('Failed host lookup')) {
        throw Exception('خطا در اتصال به سرور. لطفاً اینترنت یا DNS گوشی خود را بررسی کنید.');
      }
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  static Future<void> _saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('authToken', token);
  }
}