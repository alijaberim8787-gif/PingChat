import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = 'https://mrpingo.ir/api'; 

  static Future<Map<String, dynamic>> login(String username, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password}),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      await _saveToken(data['token']);
      return data['user'];
    } else {
      throw Exception(data['message'] ?? 'خطا در ورود');
    }
  }

  static Future<Map<String, dynamic>> register(String username, String password, String displayName) async {
    final response = await http.post(
      Uri.parse('$baseUrl/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password, 'displayName': displayName}),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode == 201) {
      await _saveToken(data['token']);
      return data['user'];
    } else {
      throw Exception(data['message'] ?? 'خطا در ثبت‌نام');
    }
  }

  static Future<void> _saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('authToken', token);
  }
}
