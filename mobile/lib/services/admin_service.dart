import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../models/place.dart';
import 'auth_service.dart';
import 'place_service.dart' show UnauthorizedException;

class AdminReport {
  final int id;
  final int placeId;
  final String placeName;
  final String userName;
  final String type; // outlets | crowd
  final int value; // 1-3
  final String? note;
  final double distanceM;
  final String validationStatus; // valid | out_of_radius
  final String moderationStatus; // active | removed
  final String reportedAt;

  AdminReport({
    required this.id,
    required this.placeId,
    required this.placeName,
    required this.userName,
    required this.type,
    required this.value,
    required this.note,
    required this.distanceM,
    required this.validationStatus,
    required this.moderationStatus,
    required this.reportedAt,
  });

  factory AdminReport.fromJson(Map<String, dynamic> j) => AdminReport(
        id: (j['id'] as num).toInt(),
        placeId: (j['place_id'] as num).toInt(),
        placeName: j['place_name']?.toString() ?? '-',
        userName: j['user_name']?.toString() ?? '-',
        type: j['type'].toString(),
        value: (j['value'] as num).toInt(),
        note: j['note'] as String?,
        distanceM: (j['distance_m'] as num?)?.toDouble() ?? 0,
        validationStatus: j['validation_status'].toString(),
        moderationStatus: j['moderation_status'].toString(),
        reportedAt: j['reported_at']?.toString() ?? '',
      );

  String get typeLabel => type == 'outlets' ? 'Stopkontak' : 'Keramaian';

  String get valueLabel {
    const outlets = ['Tidak ada', 'Sedikit', 'Banyak'];
    const crowd = ['Sepi', 'Sedang', 'Ramai'];
    final list = type == 'outlets' ? outlets : crowd;
    return value >= 1 && value <= 3 ? list[value - 1] : '$value';
  }

  bool get removed => moderationStatus == 'removed';
  bool get outOfRadius => validationStatus != 'valid';
}

class AdminService {
  final _auth = AuthService();

  /// Tempat yang menunggu verifikasi (GET /places?status=pending, khusus admin).
  Future<List<Place>> pendingPlaces() async {
    final body = await _send('GET', '/places?status=pending&limit=50');
    final items = (body['data']['items'] as List).cast<Map<String, dynamic>>();
    return items.map(Place.fromJson).toList();
  }

  /// [status]: active | removed | all.
  Future<List<AdminReport>> reports(String status) async {
    final body = await _send('GET', '/admin/reports?status=$status&limit=50');
    final items = (body['data']['items'] as List).cast<Map<String, dynamic>>();
    return items.map(AdminReport.fromJson).toList();
  }

  /// [status]: removed (hapus) atau active (pulihkan).
  Future<void> moderate(int reportId, String status) async {
    await _send('PATCH', '/reports/$reportId/moderation', payload: {'status': status});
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
      final f = switch (method) {
        'GET' => http.get(uri, headers: headers),
        _ => http.patch(uri, headers: headers, body: jsonEncode(payload)),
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
