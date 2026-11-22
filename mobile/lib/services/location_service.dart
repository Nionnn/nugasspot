import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'auth_service.dart' show ApiException;

/// Mengambil posisi GPS beserta akurasinya, dengan pesan error yang ramah.
class LocationService {
  Future<Position> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw ApiException('Layanan lokasi mati. Aktifkan GPS lalu coba lagi.');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied) {
      throw ApiException('Izin lokasi ditolak. Izin dibutuhkan untuk memvalidasi tempat.');
    }
    if (perm == LocationPermission.deniedForever) {
      throw ApiException('Izin lokasi ditolak permanen. Aktifkan lewat Pengaturan perangkat.');
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 20),
        ),
      );
    } on TimeoutException {
      throw ApiException('Lokasi belum ditemukan. Pindah ke area terbuka lalu coba lagi.');
    }
  }
}
