import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Mengubah koordinat menjadi alamat teks (reverse geocoding) lewat Nominatim
/// milik OpenStreetMap, sumber data yang sama dengan peta di aplikasi.
///
/// Sifatnya hanya bantuan: bila gagal (offline, timeout, tidak ada hasil)
/// mengembalikan null dan pengguna tinggal mengetik alamat sendiri.
/// Kebijakan Nominatim: maksimal 1 permintaan per detik dan wajib User-Agent.
class AddressService {
  static const _host = 'nominatim.openstreetmap.org';

  Future<String?> fromCoordinates(double lat, double lng) async {
    try {
      final uri = Uri.https(_host, '/reverse', {
        'format': 'jsonv2',
        'lat': lat.toString(),
        'lon': lng.toString(),
        'zoom': '18',
        'addressdetails': '1',
        'accept-language': 'id',
      });
      final res = await http.get(uri, headers: {
        'User-Agent': 'NugasSpot/1.0 (tugas kuliah)',
      }).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final body = jsonDecode(res.body);
      if (body is! Map<String, dynamic>) return null;
      return _format(body);
    } on TimeoutException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Menyusun alamat pendek: jalan + nomor, kelurahan/kecamatan, kota.
  /// Bila bagian jalan tidak ada, memakai display_name dari Nominatim.
  String? _format(Map<String, dynamic> body) {
    final a = body['address'];
    if (a is Map<String, dynamic>) {
      String? pick(List<String> keys) {
        for (final k in keys) {
          final v = a[k];
          if (v is String && v.trim().isNotEmpty) return v.trim();
        }
        return null;
      }

      final road = pick(['road', 'pedestrian', 'footway', 'path']);
      final number = pick(['house_number']);
      final area = pick(['neighbourhood', 'suburb', 'village', 'quarter']);
      final district = pick(['city_district', 'municipality', 'county']);
      final city = pick(['city', 'town', 'regency', 'state_district']);

      final street =
          road == null ? null : (number == null ? road : '$road No. $number');
      final parts = <String>[
        ?street,
        ?area,
        ?district,
        ?city,
      ];
      if (street != null && parts.length >= 2) return parts.join(', ');
    }
    final display = body['display_name'];
    if (display is String && display.trim().length >= 5) {
      final s = display.trim();
      return s.length > 255 ? s.substring(0, 255) : s;
    }
    return null;
  }
}
