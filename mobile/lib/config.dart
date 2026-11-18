import 'package:flutter/foundation.dart';

class AppConfig {
  static const int port = 3000;

  /// Chrome (web) & iOS simulator: localhost.
  /// Android emulator: 10.0.2.2 (alias ke localhost komputer).
  /// HP fisik: ganti manual dengan IP LAN komputer, mis. 192.168.1.10.
  static String get baseUrl {
    if (kIsWeb) return 'http://localhost:$port/api/v1';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:$port/api/v1';
    }
    return 'http://localhost:$port/api/v1';
  }
}
