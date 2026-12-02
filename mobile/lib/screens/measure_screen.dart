import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import '../models/place.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/measurement_service.dart';
import '../services/noise_meter.dart';
import '../services/place_service.dart' show UnauthorizedException;
import 'login_screen.dart';

enum _Stage { idle, running, ready, submitting, done }

/// Alur pengukuran: lokasi GPS -> kebisingan (10 dtk) -> ping & download ->
/// pratinjau -> kirim. Validasi jarak/akurasi dilakukan backend.
class MeasureScreen extends StatefulWidget {
  final Place place;
  const MeasureScreen({super.key, required this.place});

  @override
  State<MeasureScreen> createState() => _MeasureScreenState();
}

class _MeasureScreenState extends State<MeasureScreen> {
  final _svc = MeasurementService();
  final _noise = NoiseMeter();
  final _loc = LocationService();

  _Stage _stage = _Stage.idle;
  bool _simulate = false;
  String _phase = '';
  double _progress = 0;
  double? _liveDb;
  String? _error;

  double? _lat, _lng, _acc, _noiseDb, _pingMs, _downMbps;
  bool _isSimulated = false;
  DateTime? _measuredAt;
  SubmitOutcome? _outcome;

  @override
  void dispose() {
    _noise.dispose();
    super.dispose();
  }

  void _set(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  Future<void> _sessionExpired() async {
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Future<void> _run() async {
    _set(() {
      _stage = _Stage.running;
      _error = null;
      _outcome = null;
      _progress = 0;
      _liveDb = null;
      _noiseDb = _pingMs = _downMbps = null;
    });
    try {
      // 1. Lokasi
      _set(() => _phase = 'Mengambil lokasi GPS…');
      if (_simulate) {
        _lat = widget.place.latitude;
        _lng = widget.place.longitude;
        _acc = 10;
        _isSimulated = true;
      } else {
        final pos = await _loc.current();
        _lat = pos.latitude;
        _lng = pos.longitude;
        _acc = pos.accuracy;
        _isSimulated = pos.isMocked; // lokasi palsu terdeteksi (Android)
      }

      // 2. Kebisingan
      _set(() => _phase = 'Mengukur kebisingan (10 detik)… tetap diam dan jangan bicara');
      final db = await _noise.measure(
        onUpdate: (level, progress) => _set(() {
          _liveDb = level;
          _progress = progress;
        }),
      );
      _noiseDb = db;

      // 3. Internet
      _set(() {
        _phase = 'Mengukur ping…';
        _progress = 0;
      });
      _pingMs = await _svc.measurePing();
      _set(() => _phase = 'Mengukur kecepatan download…');
      _downMbps = await _svc.measureDownload();

      _set(() {
        _measuredAt = DateTime.now();
        _stage = _Stage.ready;
      });
    } on UnauthorizedException {
      await _sessionExpired();
    } on ApiException catch (e) {
      _set(() {
        _error = e.message;
        _stage = _Stage.idle;
      });
    } catch (_) {
      _set(() {
        _error = 'Terjadi kesalahan saat mengukur. Coba lagi.';
        _stage = _Stage.idle;
      });
    }
  }

  Future<void> _submit() async {
    _set(() {
      _stage = _Stage.submitting;
      _error = null;
    });
    try {
      final outcome = await _svc.submit(
        placeId: widget.place.id,
        noiseDb: _noiseDb!,
        downloadMbps: _downMbps!,
        pingMs: _pingMs!,
        latitude: _lat!,
        longitude: _lng!,
        accuracyM: _acc!,
        isSimulated: _isSimulated,
        measuredAt: _measuredAt!,
      );
      _set(() {
        _outcome = outcome;
        _stage = _Stage.done;
      });
    } on UnauthorizedException {
      await _sessionExpired();
    } on ApiException catch (e) {
      // Hasil pengukuran dipertahankan agar bisa dikirim ulang.
      _set(() {
        _error = e.message;
        _stage = _Stage.ready;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ukur tempat')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _header(),
          const SizedBox(height: 16),
          // Mode simulasi hanya untuk pengembangan (emulator/Chrome), tidak tampil di rilis.
          if (kDebugMode && (_stage == _Stage.idle || _stage == _Stage.ready))
            _simulateSwitch(),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 16),
          switch (_stage) {
            _Stage.idle => _idleView(),
            _Stage.running => _runningView(),
            _Stage.ready || _Stage.submitting => _readyView(),
            _Stage.done => _doneView(),
          },
        ],
      ),
    );
  }

  Widget _header() {
    final t = Theme.of(context).textTheme;
    final p = widget.place;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(p.name, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          'Pengukuran sah jika Anda berada dalam ${p.radiusM} m dari titik tempat '
          'dan akurasi GPS 50 m atau lebih baik. Speed test mengukur koneksi internet tempat ini selama sekitar 7 detik dan memakai data hingga 80 MB (lebih hemat jika koneksi lambat).',
        ),
      ],
    );
  }

  Widget _simulateSwitch() => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Mode simulasi (emulator)'),
        subtitle: const Text(
            'Memakai koordinat tempat. Data diberi label simulasi dan tidak dihitung pada skor.'),
        value: _simulate,
        onChanged: (v) => setState(() => _simulate = v),
      );

  Widget _idleView() => FilledButton.icon(
        onPressed: _run,
        icon: const Icon(Icons.speed),
        label: Text(_error == null ? 'Mulai pengukuran' : 'Coba lagi'),
      );

  Widget _runningView() {
    final db = _liveDb;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(value: _progress == 0 ? null : _progress),
        const SizedBox(height: 12),
        Text(_phase),
        if (db != null) ...[
          const SizedBox(height: 8),
          Text('${db.toStringAsFixed(0)} dB',
              style: Theme.of(context).textTheme.displaySmall),
        ],
      ],
    );
  }

  Widget _readyView() {
    final busy = _stage == _Stage.submitting;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Pratinjau hasil', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        _row('Lokasi',
            '${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)} (±${_acc!.toStringAsFixed(0)} m)'),
        _row('Kebisingan', '${_noiseDb!.toStringAsFixed(1)} dB (estimasi, indikator relatif)'),
        _row('Ping', '${_pingMs!.toStringAsFixed(0)} ms'),
        _row('Download', '${_downMbps!.toStringAsFixed(1)} Mbps'),
        if (_isSimulated)
          _row('Label', 'Data simulasi (tidak dihitung pada skor)'),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : _submit,
          child: busy
              ? const SizedBox(
                  height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kirim pengukuran'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: busy ? null : _run,
          child: const Text('Ukur ulang'),
        ),
      ],
    );
  }

  Widget _doneView() {
    final o = _outcome!;
    final scheme = Theme.of(context).colorScheme;
    final detail = (!o.accepted && o.validationStatus == 'rejected_distance' &&
            o.distanceM != null && o.radiusM != null)
        ? 'Jarak Anda ${o.distanceM} m dari titik tempat, batasnya ${o.radiusM} m.'
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(o.accepted ? Icons.check_circle : Icons.error_outline,
                color: o.accepted ? scheme.primary : scheme.error, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Text(o.message,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
          ],
        ),
        if (detail != null) ...[const SizedBox(height: 8), Text(detail)],
        if (o.accepted) ...[
          const SizedBox(height: 12),
          if (o.noiseScore != null)
            _row('Skor tenang', '${o.noiseScore!.toStringAsFixed(1)} / 10'),
          if (o.internetScore != null)
            _row('Skor internet', '${o.internetScore!.toStringAsFixed(1)} / 10'),
        ],
        const SizedBox(height: 20),
        if (o.accepted)
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Selesai'),
          )
        else ...[
          FilledButton(onPressed: _run, child: const Text('Ukur lagi')),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Kembali'),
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
              width: 110,
              child: Text(label, style: Theme.of(context).textTheme.labelLarge),
            ),
            Expanded(child: Text(value)),
          ],
        ),
      );
}
