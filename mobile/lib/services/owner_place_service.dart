import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import 'auth_service.dart';
import 'place_service.dart' show UnauthorizedException;

class OwnerPlaceInfo {
  final int id;
  final String name;
  final String address;
  final String? description;
  final String? openTime; // HH:MM
  final String? closeTime; // HH:MM

  OwnerPlaceInfo({
    required this.id,
    required this.name,
    required this.address,
    required this.description,
    required this.openTime,
    required this.closeTime,
  });

  factory OwnerPlaceInfo.fromJson(Map<String, dynamic> j) => OwnerPlaceInfo(
        id: (j['id'] as num).toInt(),
        name: j['name']?.toString() ?? '-',
        address: j['address']?.toString() ?? '',
        description: j['description'] as String?,
        openTime: j['open_time'] as String?,
        closeTime: j['close_time'] as String?,
      );
}

class OwnerPlaceService {
  final _auth = AuthService();

  Future<OwnerPlaceInfo> get(int placeId) async {
    final body = await _send('GET', '/owner/places/$placeId');
    return OwnerPlaceInfo.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// Kirim null untuk mengosongkan field.
  Future<OwnerPlaceInfo> update(int placeId,
      {String? description, String? openTime, String? closeTime}) async {
    final body = await _send('PATCH', '/owner/places/$placeId', payload: {
      'description': description,
      'open_time': openTime,
      'close_time': closeTime,
    });
    return OwnerPlaceInfo.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> _send(String method, String path,
      {Map<String, dynamic>? payload}) async {
    final token = await _auth.getToken();
    final headers = <String, String>{
      if (token != null) 'Authorization': 'Bearer $token',
      if (payload != null) 'Content-Type': 'application/json',
    };
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    http.Response res;
    try {
      final f = method == 'GET'
          ? http.get(uri, headers: headers)
          : http.patch(uri, headers: headers, body: jsonEncode(payload));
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
      final errs = body['errors'];
      if (errs is Map && errs.isNotEmpty) {
        final first = errs.values.first;
        throw ApiException((first is List && first.isNotEmpty ? first.first : first).toString());
      }
      throw ApiException(body['message']?.toString() ?? 'Terjadi kesalahan');
    }
    return body;
  }
}
