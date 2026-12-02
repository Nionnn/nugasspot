import 'package:flutter/foundation.dart';

class AppConfig {
  static const int port = 3000;

  /// Speed test memakai server publik Cloudflare, BUKAN backend NugasSpot, supaya
  /// yang terukur adalah koneksi internet tempat tersebut (bukan Wi-Fi ke laptop).
  /// Token login tidak pernah dikirim ke server ini.
  static const String speedTestBase = 'https://speed.cloudflare.com';

  /// Parameter speed test download (lihat MeasurementService.measureDownload).
  /// Beberapa koneksi paralel + waktu tetap, supaya mendekati Fast.com/Speedtest.
  static const int speedTestStreams = 4;
  static const int speedTestChunkBytes = 25 * 1000 * 1000; // per permintaan
  static const Duration speedTestWarmup = Duration(seconds: 1); // tidak dihitung
  static const int speedTestWarmupBytes = 10 * 1000 * 1000; // atau 10 MB pertama
  static const Duration speedTestMaxDuration = Duration(seconds: 7);
  static const Duration speedTestMinWindow = Duration(milliseconds: 1500);

  /// Batas total data per pengukuran (hemat kuota di koneksi sangat cepat).
  static const int speedTestByteCap = 80 * 1000 * 1000;

  /// Alamat server untuk HP fisik: flutter run --dart-define=API_HOST=192.168.1.10
  static const String _host = String.fromEnvironment('API_HOST');

  /// Chrome (web) & iOS simulator: localhost.
  /// Android emulator: 10.0.2.2 (alias ke localhost komputer).
  /// HP fisik: ganti manual dengan IP LAN komputer, mis. 192.168.1.10.
  /// Alamat server di internet (setelah deploy), lengkap dengan https dan tanpa
  /// port: flutter run --release --dart-define=API_URL=https://nama-app.up.railway.app
  /// Kalau diisi, API_URL dipakai lebih dulu daripada API_HOST.
  static const String _url = String.fromEnvironment('API_URL');

  static String get baseUrl {
    if (_url.isNotEmpty) {
      final base = _url.endsWith('/') ? _url.substring(0, _url.length - 1) : _url;
      return '$base/api/v1';
    }
    if (_host.isNotEmpty) return 'http://$_host:$port/api/v1';
    if (kIsWeb) return 'http://localhost:$port/api/v1';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:$port/api/v1';
    }
    return 'http://localhost:$port/api/v1';
  }
}
