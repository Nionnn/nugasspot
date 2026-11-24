import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../models/place.dart';
import 'auth_service.dart';
import 'place_service.dart' show UnauthorizedException;

/// Favorit milik mahasiswa yang sedang masuk (backend: /favorites).
class FavoriteService {
  final _auth = AuthService();

  Future<List<Place>> list() async {
    final body = await _send('GET', '/favorites');
    final items = (body['data']['items'] as List).cast<Map<String, dynamic>>();
    return items.map(Place.fromJson).toList();
  }

  Future<Set<int>> ids() async => (await list()).map((p) => p.id).toSet();

  /// [favorite] true = tambah, false = hapus. Aman dipanggil berulang.
  Future<void> set(int placeId, bool favorite) async {
    await _send(favorite ? 'PUT' : 'DELETE', '/places/$placeId/favorite');
  }

  Future<Map<String, dynamic>> _send(String method, String path) async {
    final token = await _auth.getToken();
    final headers = <String, String>{if (token != null) 'Authorization': 'Bearer $token'};
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    http.Response res;
    try {
      final f = switch (method) {
        'GET' => http.get(uri, headers: headers),
        'PUT' => http.put(uri, headers: headers),
        _ => http.delete(uri, headers: headers),
      };
      res = await f.timeout(const Duration(seconds: 10));
    } catch (_) {
      throw ApiException('Tidak dapat terhubung ke server. Pastikan backend sudah berjalan.');
    }
    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('Respons server tidak dikenali (${res.statusCode})');
    }
    if (res.statusCode == 401) {
      throw UnauthorizedException(body['message']?.toString() ?? 'Sesi berakhir, silakan masuk lagi');
    }
    if (body['success'] != true) {
      throw ApiException(body['message']?.toString() ?? 'Terjadi kesalahan');
    }
    return body;
  }
}
