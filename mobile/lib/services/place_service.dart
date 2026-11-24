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

  Future<List<Place>> list({
    String? q,
    double? minScore,
    double? maxScore,
    double? lat,
    double? lng,
    double? radiusKm,
    String sort = 'name',
  }) async {
    final params = <String, String>{'sort': sort, 'limit': '50'};
    if (q != null && q.isNotEmpty) params['q'] = q;
    if (minScore != null) params['min_score'] = minScore.toString();
    if (maxScore != null) params['max_score'] = maxScore.toString();
    if (lat != null && lng != null && radiusKm != null) {
      params['lat'] = lat.toString();
      params['lng'] = lng.toString();
      params['radius_km'] = radiusKm.toString();
    }
    final uri = Uri.parse('${AppConfig.baseUrl}/places').replace(queryParameters: params);
    final body = await _send('GET', uri);
    final items = (body['data']['items'] as List).cast<Map<String, dynamic>>();
    return items.map(Place.fromJson).toList();
  }

  Future<Place> detail(int id) async {
    final body = await _send('GET', Uri.parse('${AppConfig.baseUrl}/places/$id'));
    return Place.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// Mahasiswa: status awal pending. Admin: langsung verified.
  Future<Place> create(Map<String, dynamic> payload) async {
    final body = await _send(
      'POST',
      Uri.parse('${AppConfig.baseUrl}/places'),
      payload: payload,
    );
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
      final future = switch (method) {
        'GET' => http.get(uri, headers: headers),
        'POST' => http.post(uri, headers: headers, body: jsonEncode(payload)),
        _ => http.patch(uri, headers: headers, body: jsonEncode(payload)),
      };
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
      final errs = body['errors'];
      if (errs is Map && errs.isNotEmpty) {
        final first = errs.values.first;
        final msg = first is List && first.isNotEmpty ? first.first : first;
        throw ApiException(msg.toString());
      }
      throw ApiException(body['message']?.toString() ?? 'Terjadi kesalahan');
    }
    return body;
  }
}
