import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = 'https://mrpingo.ir/api';
  static const Duration _timeout = Duration(seconds: 15);

  static Future<Map<String, String>> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static dynamic _decode(http.Response response) {
    try {
      final utf8Body = utf8.decode(response.bodyBytes); // جلوگیری از خرابی متن فارسی
      return jsonDecode(utf8Body);
    } catch (_) {
      return null;
    }
  }

  static String _handleError(dynamic e) {
    final err = e.toString();
    if (err.contains('SocketException') || err.contains('Failed host lookup')) {
      return 'اتصال به سرور برقرار نشد. اینترنت خود را بررسی کنید.';
    }
    if (err.contains('TimeoutException')) {
      return 'زمان درخواست به پایان رسید. لطفاً دوباره تلاش کنید.';
    }
    return err.replaceAll('Exception: ', '');
  }

  static Future<Map<String, dynamic>> login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'), 
        headers: await _getHeaders(), 
        body: jsonEncode({'username': username, 'password': password})
      ).timeout(_timeout);
      
      final data = _decode(response);
      if (response.statusCode == 200) {
        await _saveUserData(data['token'], data['user']);
        return data['user'];
      }
      throw Exception(data?['message'] ?? 'خطا در ورود');
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  static Future<Map<String, dynamic>> register(String username, String password, String displayName) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/register'), 
        headers: await _getHeaders(), 
        body: jsonEncode({'username': username, 'password': password, 'displayName': displayName})
      ).timeout(_timeout);
      
      final data = _decode(response);
      if (response.statusCode == 200 || response.statusCode == 201) {
        await _saveUserData(data['token'], data['user']);
        return data['user'];
      }
      throw Exception(data?['message'] ?? 'خطا در ثبت‌نام');
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  static Future<void> _saveUserData(String token, Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    await prefs.setString('user_data', jsonEncode(user));
  }

  static Future<Map<String, dynamic>?> getSavedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('user_data');
    if (saved == null) return null;
    return jsonDecode(saved);
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }
}