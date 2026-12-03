import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  // آدرس دقیق هاست شما
  static const String baseUrl = 'https://mrpingo.ir/api';

  // --- توابع احراز هویت ---
  static Future<Map<String, dynamic>> login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      ).timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        await _saveUserData(data['user']);
        return data['user'];
      } else {
        throw Exception(data['message'] ?? 'نام کاربری یا رمز عبور اشتباه است');
      }
    } catch (e) {
      throw Exception(_handleError(e));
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
      // رفع باگ: هم کد 200 و هم 201 را قبول میکنیم
      if (response.statusCode == 200 || response.statusCode == 201) {
        await _saveUserData(data['user']);
        return data['user'];
      } else {
        throw Exception(data['message'] ?? 'خطا در ثبت‌نام');
      }
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  // --- توابع پیام‌ها ---
  static Future<bool> sendMessage(int senderId, int receiverId, String text) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/send_message'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'sender_id': senderId, 'receiver_id': receiverId, 'text': text}),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<List<dynamic>> getMessages(int user1, int user2) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/get_messages/$user1/$user2')).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  // --- مدیریت خطاها و ذخیره اطلاعات ---
  static String _handleError(dynamic e) {
    String errorMsg = e.toString().replaceAll('Exception: ', '');
    if (errorMsg.contains('SocketException') || errorMsg.contains('Failed host lookup')) {
      return 'خطا در اتصال به سرور. اینترنت خود را بررسی کنید.';
    }
    return errorMsg;
  }

  static Future<void> _saveUserData(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_data', jsonEncode(user));
  }
  
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_data');
  }
}