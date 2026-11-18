import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../models/place.dart';
import 'auth_service.dart';

/// Token ditolak server (kedaluwarsa/tidak valid): pengguna harus login ulang.
class UnauthorizedException extends ApiException {
  UnauthorizedException(super.message);
}

class PlaceService {
  final _auth = AuthService();

  Future<List<Place>> list({String? q, double? minScore, String sort = 'name'}) async {
    final params = <String, String>{'sort': sort, 'limit': '50'};
    if (q != null && q.isNotEmpty) params['q'] = q;
    if (minScore != null) params['min_score'] = minScore.toString();
    final uri = Uri.parse('${AppConfig.baseUrl}/places').replace(queryParameters: params);
    final body = await _send('GET', uri);
    final items = (body['data']['items'] as List).cast<Map<String, dynamic>>();
    return items.map(Place.fromJson).toList();
  }

  Future<Place> detail(int id) async {
    final body = await _send('GET', Uri.parse('${AppConfig.baseUrl}/places/$id'));
    return Place.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// Khusus admin. status: 'verified' atau 'rejected'.
  Future<Place> setVerification(int id, String status) async {
    final body = await _send(
      'PATCH',
      Uri.parse('${AppConfig.baseUrl}/places/$id/verification'),
      payload: {'status': status},
    );
    return Place.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> _send(String method, Uri uri,
      {Map<String, dynamic>? payload}) async {
    final token = await _auth.getToken();
    final headers = <String, String>{
      if (token != null) 'Authorization': 'Bearer $token',
      if (payload != null) 'Content-Type': 'application/json',
    };

    http.Response res;
    try {
      final future = method == 'GET'
          ? http.get(uri, headers: headers)
          : http.patch(uri, headers: headers, body: jsonEncode(payload));
      res = await future.timeout(const Duration(seconds: 10));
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

    if (res.statusCode == 401) {
      throw UnauthorizedException(
          body['message']?.toString() ?? 'Sesi berakhir, silakan masuk lagi');
    }
    if (body['success'] != true) {
      throw ApiException(body['message']?.toString() ?? 'Terjadi kesalahan');
    }
    return body;
  }
}
