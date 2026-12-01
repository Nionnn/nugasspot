import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import 'auth_service.dart';
import 'place_service.dart' show UnauthorizedException;

/// Hasil pengiriman pengukuran. [accepted] false = ditolak validasi GPS (data tetap
/// tersimpan di server untuk audit), bukan error jaringan.
class SubmitOutcome {
  final bool accepted;
  final String message;
  final String validationStatus;
  final int? distanceM;
  final int? radiusM;
  final double? noiseScore;
  final double? internetScore;

  const SubmitOutcome({
    required this.accepted,
    required this.message,
    required this.validationStatus,
    this.distanceM,
    this.radiusM,
    this.noiseScore,
    this.internetScore,
  });
}

class MeasurementService {
  final _auth = AuthService();

  Future<Map<String, String>> _headers({bool json = false}) async {
    final token = await _auth.getToken();
    return {
      if (token != null) 'Authorization': 'Bearer $token',
      if (json) 'Content-Type': 'application/json',
    };
  }

  static const _noConnection =
      'Tidak dapat terhubung ke server. Pastikan backend sudah berjalan.';

  static const _speedTestFailed =
      'Speed test gagal. Pastikan Wi-Fi atau data seluler tempat ini terhubung ke internet.';

  Uri _speedUri(int bytes) => Uri.parse('${AppConfig.speedTestBase}/__down').replace(
        queryParameters: {
          'bytes': '$bytes',
          // Pencegah cache supaya setiap pengukuran benar-benar menempuh jaringan.
          'r': '${DateTime.now().microsecondsSinceEpoch}',
        },
      );

  /// Ping = median waktu respons permintaan kosong (0 byte) ke server speed test
  /// publik. Permintaan pertama dibuang (pemanasan koneksi: DNS, TCP, TLS).
  /// Header Authorization sengaja tidak dikirim ke pihak ketiga.
  Future<double> measurePing({int samples = 5}) async {
    final client = http.Client();
    final times = <double>[];
    try {
      for (var i = 0; i < samples + 1; i++) {
        final sw = Stopwatch()..start();
        final res = await client.get(_speedUri(0)).timeout(const Duration(seconds: 5));
        sw.stop();
        if (res.statusCode != 200) throw ApiException(_speedTestFailed);
        if (i > 0) times.add(sw.elapsedMicroseconds / 1000);
      }
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(_speedTestFailed);
    } finally {
      client.close();
    }
    times.sort();
    return times[times.length ~/ 2];
  }

  /// Download (Mbps) dari server speed test publik. Waktu mencakup latensi
  /// permintaan, jadi hasilnya sedikit lebih rendah dari kecepatan murni.
  Future<double> measureDownload({int bytes = AppConfig.speedTestBytes}) async {
    final client = http.Client();
    try {
      final sw = Stopwatch()..start();
      final res = await client.get(_speedUri(bytes)).timeout(const Duration(seconds: 30));
      sw.stop();
      if (res.statusCode != 200) throw ApiException(_speedTestFailed);
      final seconds = sw.elapsedMicroseconds / 1e6;
      if (res.bodyBytes.length != bytes || seconds <= 0) {
        throw ApiException('Data uji tidak lengkap. Coba lagi.');
      }
      final mbps = (res.bodyBytes.length * 8) / 1e6 / seconds;
      return mbps > 2000 ? 2000 : mbps; // batas validasi backend
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Speed test gagal atau terlalu lama. Periksa koneksi lalu coba lagi.');
    } finally {
      client.close();
    }
  }

  Future<SubmitOutcome> submit({
    required int placeId,
    required double noiseDb,
    required double downloadMbps,
    required double pingMs,
    required double latitude,
    required double longitude,
    required double accuracyM,
    required bool isSimulated,
    required DateTime measuredAt,
  }) async {
    final uri = Uri.parse('${AppConfig.baseUrl}/places/$placeId/measurements');
    final payload = {
      'noise_db': double.parse(noiseDb.toStringAsFixed(1)),
      'download_mbps': double.parse(downloadMbps.toStringAsFixed(2)),
      'ping_ms': double.parse(pingMs.toStringAsFixed(2)),
      'latitude': latitude,
      'longitude': longitude,
      'accuracy_m': double.parse(accuracyM.toStringAsFixed(1)),
      'measured_at': measuredAt.toUtc().toIso8601String(),
      'is_simulated': isSimulated,
    };

    http.Response res;
    try {
      res = await http
          .post(uri, headers: await _headers(json: true), body: jsonEncode(payload))
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      throw ApiException(_noConnection);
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

    final data = body['data'];
    double? num0(dynamic v) => v is num ? v.toDouble() : null;

    if (body['success'] == true && data is Map<String, dynamic>) {
      return SubmitOutcome(
        accepted: true,
        message: body['message']?.toString() ?? 'Pengukuran tersimpan',
        validationStatus: data['validation_status']?.toString() ?? 'valid',
        distanceM: (data['distance_m'] as num?)?.toInt(),
        radiusM: (data['radius_m'] as num?)?.toInt(),
        noiseScore: num0(data['noise_score']),
        internetScore: num0(data['internet_score']),
      );
    }

    // Ditolak validasi GPS: 422 + data.validation_status (data tetap tersimpan).
    if (data is Map<String, dynamic> && data['validation_status'] is String) {
      return SubmitOutcome(
        accepted: false,
        message: body['message']?.toString() ?? 'Pengukuran ditolak',
        validationStatus: data['validation_status'] as String,
        distanceM: (data['distance_m'] as num?)?.toInt(),
        radiusM: (data['radius_m'] as num?)?.toInt(),
      );
    }

    final errs = body['errors'];
    if (errs is Map && errs.isNotEmpty) {
      final first = errs.values.first;
      final msg = first is List && first.isNotEmpty ? first.first : first;
      throw ApiException(msg.toString());
    }
    throw ApiException(body['message']?.toString() ?? 'Terjadi kesalahan');
  }
}
