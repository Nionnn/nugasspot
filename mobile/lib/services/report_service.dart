import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import 'auth_service.dart';
import 'place_service.dart' show UnauthorizedException;

/// Rincian Skor Nugas dari GET /places/:id/score.
class ScoreDetail {
  final double? score; // null = data belum memadai
  final String status; // ok | insufficient
  final int sampleCount;
  final int minSamples;
  final Map<String, double?> components; // quiet, internet, outlets, crowd
  final Map<String, double> weightsUsed;
  final int outliersDropped;
  final int outletReports;
  final int crowdReports;

  ScoreDetail({
    required this.score,
    required this.status,
    required this.sampleCount,
    required this.minSamples,
    required this.components,
    required this.weightsUsed,
    required this.outliersDropped,
    required this.outletReports,
    required this.crowdReports,
  });

  bool get sufficient => status == 'ok' && score != null;

  factory ScoreDetail.fromJson(Map<String, dynamic> j) {
    double? d(dynamic v) => v is num ? v.toDouble() : null;
    final comps = (j['components'] as Map?) ?? {};
    final w = (j['weights_used'] as Map?) ?? {};
    final rc = (j['report_counts'] as Map?) ?? {};
    return ScoreDetail(
      score: d(j['score']),
      status: j['status']?.toString() ?? 'insufficient',
      sampleCount: (j['sample_count'] as num?)?.toInt() ?? 0,
      minSamples: (j['min_samples'] as num?)?.toInt() ?? 3,
      components: {for (final e in comps.entries) e.key.toString(): d(e.value)},
      weightsUsed: {
        for (final e in w.entries)
          if (d(e.value) != null) e.key.toString(): d(e.value)!
      },
      outliersDropped: (j['outliers_dropped'] as num?)?.toInt() ?? 0,
      outletReports: (rc['outlets'] as num?)?.toInt() ?? 0,
      crowdReports: (rc['crowd'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Hasil pengiriman laporan. [otherAvailable] false bila jenis lainnya masih dalam jeda.
class ReportResult {
  final String message;
  final bool otherAvailable;
  const ReportResult(this.message, this.otherAvailable);
}

class ReportService {
  final _auth = AuthService();

  Future<ScoreDetail> score(int placeId) async {
    final body = await _send('GET', Uri.parse('${AppConfig.baseUrl}/places/$placeId/score'));
    return ScoreDetail.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// type: 'outlets' | 'crowd'; value: 1-3. Mengembalikan pesan sukses dari server.
  /// Ditolak server (di luar radius, jeda 30 menit, dst.) dilempar sebagai ApiException.
  Future<ReportResult> submit({
    required int placeId,
    required String type,
    required int value,
    String? note,
    required double latitude,
    required double longitude,
    required double accuracyM,
  }) async {
    final body = await _send(
      'POST',
      Uri.parse('${AppConfig.baseUrl}/places/$placeId/reports'),
      payload: {
        'type': type,
        'value': value,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        'latitude': latitude,
        'longitude': longitude,
        'accuracy_m': double.parse(accuracyM.toStringAsFixed(1)),
      },
    );
    final data = body['data'];
    final avail = data is Map && data['other_type_available'] == false ? false : true;
    return ReportResult(body['message']?.toString() ?? 'Laporan tersimpan', avail);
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
      final f = method == 'GET'
          ? http.get(uri, headers: headers)
          : http.post(uri, headers: headers, body: jsonEncode(payload));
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
