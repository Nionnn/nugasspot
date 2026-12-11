import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/place.dart';
import '../services/auth_service.dart';
import '../services/place_service.dart';
import '../widgets/place_views.dart';
import 'admin_place_edit_screen.dart';
import 'measure_screen.dart';
import 'report_screen.dart';
import '../services/favorite_service.dart';
import '../widgets/score_breakdown.dart';

class PlaceDetailScreen extends StatefulWidget {
  final int placeId;
  final AppUser user;
  const PlaceDetailScreen({super.key, required this.placeId, required this.user});

  @override
  State<PlaceDetailScreen> createState() => _PlaceDetailScreenState();
}

class _PlaceDetailScreenState extends State<PlaceDetailScreen> {
  final _service = PlaceService();
  Place? _place;
  bool _loading = true;
  bool _busy = false;
  int _scoreVersion = 0;
  final _favs = FavoriteService();
  bool _fav = false;
  bool get _isStudent => widget.user.role == 'student';
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await _service.detail(widget.placeId);
      if (mounted) setState(() => _place = p);
      if (_isStudent) {
        try {
          final ids = await _favs.ids();
          if (mounted) setState(() => _fav = ids.contains(widget.placeId));
        } catch (_) {
          // status hati dibiarkan; detail tempat tetap tampil
        }
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFav() async {
    final add = !_fav;
    setState(() => _fav = add);
    try {
      await _favs.set(widget.placeId, add);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _fav = !add);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _verify(String status) async {
    setState(() => _busy = true);
    try {
      await _service.setVerification(widget.placeId, status);
      if (!mounted) return;
      Navigator.of(context).pop(true); // beri tahu daftar agar dimuat ulang
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _openReport(Place p) async {
    final msg = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => ReportScreen(place: p)),
    );
    if (msg == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    setState(() => _scoreVersion++);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = _place;
    return Scaffold(
      appBar: AppBar(
        title: Text(p?.name ?? 'Detail tempat'),
        actions: [
          if (_isStudent && p != null && p.status == 'verified')
            IconButton(
              tooltip: _fav ? 'Hapus dari favorit' : 'Tambah ke favorit',
              icon: Icon(_fav ? Icons.favorite : Icons.favorite_border,
                  color: _fav ? Colors.red : null),
              onPressed: _toggleFav,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton(onPressed: _load, child: const Text('Coba lagi')),
                      ],
                    ),
                  ),
                )
              : _content(p!),
    );
  }

  Widget _content(Place p) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final point = LatLng(p.latitude, p.longitude);
    // Jam buka sama dengan jam tutup (mis. 06:00 – 06:00) berarti buka 24 jam.
    final hours = (p.openTime != null && p.closeTime != null)
        ? (p.openTime == p.closeTime
            ? 'Buka 24 jam'
            : '${p.openTime} – ${p.closeTime}')
        : 'Belum diisi';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (p.score == null) ...[
          Text('Data belum memadai',
              style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text(
              'Skor Nugas muncul setelah ada cukup pengukuran dan laporan dari pengguna.'),
        ] else ...[
          Text('${p.scoreLabel} dari 10',
              style: t.displaySmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Skor Nugas, dari ${p.sampleCount} data pendukung'),
        ],
        if (p.status == 'verified') ...[
          const SizedBox(height: 16),
          ScoreBreakdown(key: ValueKey(_scoreVersion), placeId: p.id),
        ],
        const SizedBox(height: 20),
        SizedBox(
          height: 200,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCenter: point,
                    initialZoom: 16,
                    interactionOptions:
                        const InteractionOptions(flags: InteractiveFlag.none),
                  ),
                  children: [
                    TileLayer(urlTemplate: osmTiles, userAgentPackageName: osmUserAgent),
                    CircleLayer(circles: [
                      CircleMarker(
                        point: point,
                        radius: p.radiusM.toDouble(),
                        useRadiusInMeter: true,
                        color: scheme.primary.withValues(alpha: 0.15),
                        borderColor: scheme.primary,
                        borderStrokeWidth: 1,
                      ),
                    ]),
                    MarkerLayer(markers: [
                      Marker(
                        point: point,
                        width: 44,
                        height: 44,
                        alignment: Alignment.topCenter,
                        child: Icon(Icons.location_on, size: 40, color: scheme.primary),
                      ),
                    ]),
                  ],
                ),
                const Positioned(right: 0, bottom: 0, child: OsmAttribution()),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        _row('Alamat', p.address),
        _row('Jam buka', hours),
        _row('Radius pengukuran', '${p.radiusM} meter dari titik tempat'),
        _row('Status', p.statusLabel),
        if (p.description != null && p.description!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(p.description!),
        ],
        if (widget.user.role == 'student' && p.status == 'verified') ...[
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => MeasureScreen(place: p)),
            ),
            icon: const Icon(Icons.speed),
            label: const Text('Ukur tempat ini'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _openReport(p),
            icon: const Icon(Icons.edit_note),
            label: const Text('Laporkan stopkontak / keramaian'),
          ),
        ],
        if (widget.user.role == 'admin') ...[
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () async {
              final changed = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => AdminPlaceEditScreen(place: p)),
              );
              if (changed == true) _load();
            },
            icon: const Icon(Icons.edit_location_alt),
            label: const Text('Edit data tempat'),
          ),
        ],
        if (widget.user.role == 'admin' && p.status == 'pending') ...[
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _busy ? null : () => _verify('verified'),
                  child: const Text('Verifikasi tempat'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : () => _verify('rejected'),
                  child: const Text('Tolak tempat'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 130,
              child: Text(label, style: Theme.of(context).textTheme.labelLarge),
            ),
            Expanded(child: Text(value)),
          ],
        ),
      );
}
