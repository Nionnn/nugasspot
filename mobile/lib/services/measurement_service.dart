import 'dart:async';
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

  /// Download (Mbps) dari server speed test publik, memakai beberapa koneksi
  /// paralel seperti Fast.com/Speedtest.
  ///
  /// Cara kerja:
  /// - [AppConfig.speedTestStreams] koneksi mengunduh bersamaan; tiap koneksi
  ///   mengulang permintaan sampai waktu habis.
  /// - Detik pertama ([AppConfig.speedTestWarmup]) dibuang supaya TCP slow start
  ///   dan jabat tangan TLS tidak menurunkan angka.
  /// - Berhenti saat waktu maksimum habis atau total data mencapai batas kuota.
  /// - Mbps = byte yang diterima SETELAH pemanasan / lamanya jendela ukur.
  Future<double> measureDownload() async {
    final streams = AppConfig.speedTestStreams;
    final maxDuration = AppConfig.speedTestMaxDuration;
    final warmup = AppConfig.speedTestWarmup;
    final byteCap = AppConfig.speedTestByteCap;

    final clients = List.generate(streams, (_) => http.Client());
    final sw = Stopwatch()..start();
    var total = 0;
    var warmBytes = 0;
    var warmElapsed = Duration.zero;
    var warmMarked = false;
    var stop = false;
    var failures = 0;
    var lastByteAt = Duration.zero;

    void tick() {
      final e = sw.elapsed;
      lastByteAt = e;
      if (!warmMarked && (e >= warmup || total >= AppConfig.speedTestWarmupBytes)) {
        warmMarked = true;
        warmBytes = total;
        warmElapsed = e;
      }
      if (e >= maxDuration || total >= byteCap) stop = true;
    }

    Future<void> worker(http.Client client) async {
      while (!stop) {
        try {
          final req = http.Request('GET', _speedUri(AppConfig.speedTestChunkBytes));
          final res = await client.send(req).timeout(const Duration(seconds: 8));
          if (res.statusCode != 200) {
            failures++;
            return;
          }
          await for (final chunk in res.stream) {
            total += chunk.length;
            tick();
            if (stop) break; // berhenti membaca = koneksi dibatalkan
          }
        } catch (_) {
          failures++;
          return;
        }
      }
    }

    try {
      // Pengaman: koneksi yang macet tanpa data tidak boleh menggantung selamanya.
      await Future.wait(clients.map(worker)).timeout(maxDuration + const Duration(seconds: 4));
    } on TimeoutException {
      stop = true; // pakai data yang sudah terkumpul
    } finally {
      for (final c in clients) {
        c.close();
      }
    }
    sw.stop();

    final end = lastByteAt; // waktu byte terakhir, bukan waktu macet
    final windowSeconds = (end - warmElapsed).inMicroseconds / 1e6;
    final windowBytes = total - warmBytes;

    // Tidak ada satu pun koneksi yang menghasilkan data, atau jendela ukur terlalu
    // singkat untuk dipercaya (mis. koneksi putus di tengah).
    if (!warmMarked || total == 0 || (failures >= streams && windowBytes <= 0)) {
      throw ApiException(_speedTestFailed);
    }
    // Jendela pendek hanya wajar bila batas kuota tercapai (koneksi sangat cepat).
    final capped = total >= byteCap;
    final tooShort = windowSeconds < AppConfig.speedTestMinWindow.inMicroseconds / 1e6;
    if (windowBytes <= 0 || windowSeconds <= 0 || (tooShort && !capped)) {
      throw ApiException('Data uji tidak cukup. Coba ukur ulang.');
    }

    final mbps = (windowBytes * 8) / 1e6 / windowSeconds;
    return mbps > 2000 ? 2000 : mbps; // batas validasi backend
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
