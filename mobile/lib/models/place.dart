double _d(dynamic v) => v is num ? v.toDouble() : double.parse(v.toString());

class Place {
  final int id;
  final String name;
  final String address;
  final String? description;
  final double latitude;
  final double longitude;
  final int radiusM;
  final String? openTime;
  final String? closeTime;
  final String status; // pending | verified | rejected
  final double? score; // null = data belum memadai
  final int sampleCount;
  final double? distanceKm;

  Place({
    required this.id,
    required this.name,
    required this.address,
    required this.description,
    required this.latitude,
    required this.longitude,
    required this.radiusM,
    required this.openTime,
    required this.closeTime,
    required this.status,
    required this.score,
    required this.sampleCount,
    required this.distanceKm,
  });

  factory Place.fromJson(Map<String, dynamic> j) => Place(
        id: j['id'] as int,
        name: j['name'] as String,
        address: j['address'] as String,
        description: j['description'] as String?,
        latitude: _d(j['latitude']),
        longitude: _d(j['longitude']),
        radiusM: (j['validation_radius_m'] as num).toInt(),
        openTime: j['open_time'] as String?,
        closeTime: j['close_time'] as String?,
        status: j['verification_status'] as String,
        score: j['nugas_score'] == null ? null : _d(j['nugas_score']),
        sampleCount: (j['score_sample_count'] as num?)?.toInt() ?? 0,
        distanceKm: j['distance_km'] == null ? null : _d(j['distance_km']),
      );

  String get scoreLabel => score == null ? '–' : score!.toStringAsFixed(1);

  String get statusLabel => switch (status) {
        'pending' => 'Menunggu verifikasi',
        'rejected' => 'Ditolak',
        _ => 'Terverifikasi',
      };
}
