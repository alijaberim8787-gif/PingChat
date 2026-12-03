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
    ).timeout(const Duration(seconds: 15));
    
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      await _saveUserData(data['user']);
      return data['user'];
    }
    throw Exception(data['message'] ?? 'نام کاربری یا رمز عبور اشتباه است');
  }

  static Future<Map<String, dynamic>> register(String username, String password, String displayName) async {
    final response = await http.post(
      Uri.parse('$baseUrl/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password, 'displayName': displayName}),
    ).timeout(const Duration(seconds: 15));
    
    final data = jsonDecode(response.body);
    if (response.statusCode == 200 || response.statusCode == 201) {
      await _saveUserData(data['user']);
      return data['user'];
    }
    throw Exception(data['message'] ?? 'خطا در ثبت‌نام');
  }

  static Future<bool> sendMessage(int senderId, int receiverId, String text) async {
    final response = await http.post(
      Uri.parse('$baseUrl/send_message'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'sender_id': senderId, 'receiver_id': receiverId, 'text': text}),
    );
    return response.statusCode == 200;
  }

  static Future<List<dynamic>> getMessages(int user1, int user2) async {
    final response = await http.get(Uri.parse('$baseUrl/get_messages/$user1/$user2'));
    if (response.statusCode == 200) return jsonDecode(response.body);
    return [];
  }

  static Future<List<dynamic>> getConversations(int userId) async {
    final response = await http.get(Uri.parse('$baseUrl/conversations/$userId'));
    if (response.statusCode == 200) return jsonDecode(response.body);
    return [];
  }

  static Future<Map<String, dynamic>?> searchUser(String pingId) async {
    final response = await http.get(Uri.parse('$baseUrl/search_user/$pingId'));
    if (response.statusCode == 200) return jsonDecode(response.body);
    return null;
  }

  static Future<void> _saveUserData(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_data', jsonEncode(user));
  }
  
  // این تابع باعث خطا شده بود که الان اضافه شد
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_data');
  }
}