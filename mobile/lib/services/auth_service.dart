import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';

class AppUser {
  final int id;
  final String name;
  final String email;
  final String role;

  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as int,
        name: j['name'] as String,
        email: j['email'] as String,
        role: j['role'] as String,
      );
}

/// Dilempar saat API mengembalikan success:false atau jaringan gagal.
class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class AuthService {
  static const _tokenKey = 'token';

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  Future<AppUser> login(String email, String password) =>
      _authCall('/auth/login', {'email': email, 'password': password});

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required String role,
  }) =>
      _authCall('/auth/register', {
        'name': name,
        'email': email,
        'password': password,
        'role': role,
      });

  /// Mengembalikan user dari token tersimpan, atau null bila belum login / token kedaluwarsa.
  Future<AppUser?> currentUser() async {
    final token = await getToken();
    if (token == null) return null;
    try {
      final res = await http
          .get(
            Uri.parse('${AppConfig.baseUrl}/auth/me'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 401 || res.statusCode == 404) {
        await logout();
        return null;
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (body['success'] != true) return null;
      return AppUser.fromJson(body['data'] as Map<String, dynamic>);
    } catch (_) {
      throw ApiException('Tidak dapat terhubung ke server');
    }
  }

  Future<AppUser> _authCall(String path, Map<String, dynamic> payload) async {
    http.Response res;
    try {
      res = await http
          .post(
            Uri.parse('${AppConfig.baseUrl}$path'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      throw ApiException(
          'Tidak dapat terhubung ke server. Pastikan backend sudah berjalan.');
    }

    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('Respons server tidak dikenali (${res.statusCode})');
    }

    if (body['success'] != true) {
      // Validasi register: { errors: { field: ['pesan'] } }
      final errors = body['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final msgs = errors.values
            .expand((v) => v is List ? v : [v])
            .map((e) => e.toString())
            .join('\n');
        throw ApiException(msgs);
      }
      throw ApiException(body['message']?.toString() ?? 'Terjadi kesalahan');
    }

    final data = body['data'] as Map<String, dynamic>;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, data['token'] as String);
    return AppUser.fromJson(data['user'] as Map<String, dynamic>);
  }
}
