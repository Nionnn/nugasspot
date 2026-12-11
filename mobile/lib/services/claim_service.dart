import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../models/place.dart';
import 'auth_service.dart';
import 'place_service.dart' show UnauthorizedException;

class OwnerPlaceStat {
  final int id;
  final String name;
  final String address;
  final double? score;
  final int measurementCount;
  final int reportCount;
  final int favoriteCount;

  OwnerPlaceStat({
    required this.id,
    required this.name,
    required this.address,
    required this.score,
    required this.measurementCount,
    required this.reportCount,
    required this.favoriteCount,
  });

  factory OwnerPlaceStat.fromJson(Map<String, dynamic> j) => OwnerPlaceStat(
        id: (j['id'] as num).toInt(),
        name: j['name']?.toString() ?? '-',
        address: j['address']?.toString() ?? '',
        score: (j['nugas_score'] as num?)?.toDouble(),
        measurementCount: (j['measurement_count'] as num?)?.toInt() ?? 0,
        reportCount: (j['report_count'] as num?)?.toInt() ?? 0,
        favoriteCount: (j['favorite_count'] as num?)?.toInt() ?? 0,
      );
}

class OwnerDashboard {
  final List<OwnerPlaceStat> places;
  final int totalMeasurements;
  final int totalReports;
  final int totalFavorites;

  OwnerDashboard({
    required this.places,
    required this.totalMeasurements,
    required this.totalReports,
    required this.totalFavorites,
  });

  factory OwnerDashboard.fromJson(Map<String, dynamic> j) {
    final t = (j['totals'] as Map?) ?? const {};
    return OwnerDashboard(
      places: (j['places'] as List)
          .cast<Map<String, dynamic>>()
          .map(OwnerPlaceStat.fromJson)
          .toList(),
      totalMeasurements: (t['measurements'] as num?)?.toInt() ?? 0,
      totalReports: (t['reports'] as num?)?.toInt() ?? 0,
      totalFavorites: (t['favorites'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Dipakai untuk "klaim saya" (owner) dan daftar klaim (admin).
class ClaimItem {
  final int id;
  final int placeId;
  final String placeName;
  final String? ownerName;
  final String? ownerEmail;
  final String evidence;
  final String status; // pending | approved | rejected
  final String? adminNote;
  final String createdAt;

  ClaimItem({
    required this.id,
    required this.placeId,
    required this.placeName,
    required this.ownerName,
    required this.ownerEmail,
    required this.evidence,
    required this.status,
    required this.adminNote,
    required this.createdAt,
  });

  factory ClaimItem.fromJson(Map<String, dynamic> j) => ClaimItem(
        id: (j['id'] as num).toInt(),
        placeId: (j['place_id'] as num).toInt(),
        placeName: j['place_name']?.toString() ?? '-',
        ownerName: j['owner_name']?.toString(),
        ownerEmail: j['owner_email']?.toString(),
        evidence: j['evidence']?.toString() ?? '',
        status: j['status']?.toString() ?? 'pending',
        adminNote: j['admin_note'] as String?,
        createdAt: j['created_at']?.toString() ?? '',
      );

  bool get pending => status == 'pending';

  String get statusLabel => switch (status) {
        'approved' => 'Disetujui',
        'rejected' => 'Ditolak',
        _ => 'Menunggu',
      };
}

class ClaimService {
  final _auth = AuthService();

  Future<OwnerDashboard> dashboard() async {
    final body = await _send('GET', '/owner/dashboard');
    return OwnerDashboard.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<List<ClaimItem>> myClaims() async {
    final body = await _send('GET', '/claims/mine');
    return (body['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(ClaimItem.fromJson)
        .toList();
  }

  /// Daftar tempat yang bisa dipilih untuk diklaim (server menolak bila sudah dimiliki).
  Future<List<Place>> places({String query = ''}) async {
    final q = query.trim();
    final path = q.isEmpty
        ? '/places?limit=50'
        : '/places?limit=50&q=${Uri.encodeQueryComponent(q)}';
    final body = await _send('GET', path);
    final items = (body['data']['items'] as List).cast<Map<String, dynamic>>();
    return items.map(Place.fromJson).toList();
  }

  Future<void> claimPlace(int placeId, String evidence) async {
    await _send('POST', '/places/$placeId/claims', payload: {'evidence': evidence});
  }

  /// [status]: pending | approved | rejected | all.
  Future<List<ClaimItem>> adminClaims(String status) async {
    final body = await _send('GET', '/admin/claims?status=$status&limit=50');
    final items = (body['data']['items'] as List).cast<Map<String, dynamic>>();
    return items.map(ClaimItem.fromJson).toList();
  }

  /// [decision]: approve | reject.
  Future<void> decide(int claimId, String decision, {String? note}) async {
    await _send('PATCH', '/admin/claims/$claimId',
        payload: {'decision': decision, if (note != null && note.isNotEmpty) 'note': note});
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
        'POST' => http.post(uri, headers: headers, body: jsonEncode(payload)),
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
