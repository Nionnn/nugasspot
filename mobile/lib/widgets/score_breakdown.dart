import 'package:flutter/material.dart';
import '../services/auth_service.dart' show ApiException;
import '../services/report_service.dart';

/// Rincian Skor Nugas: empat komponen, jumlah data, dan status "belum memadai".
class ScoreBreakdown extends StatefulWidget {
  final int placeId;
  const ScoreBreakdown({super.key, required this.placeId});

  @override
  State<ScoreBreakdown> createState() => _ScoreBreakdownState();
}

class _ScoreBreakdownState extends State<ScoreBreakdown> {
  final _service = ReportService();
  ScoreDetail? _d;
  String? _error;
  bool _loading = true;

  static const _labels = {
    'quiet': 'Ketenangan',
    'internet': 'Internet',
    'outlets': 'Stopkontak',
    'crowd': 'Keramaian',
  };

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
      final d = await _service.score(widget.placeId);
      if (mounted) setState(() => _d = d);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget child;
    if (_loading) {
      child = const LinearProgressIndicator();
    } else if (_error != null) {
      child = Row(children: [
        Expanded(child: Text(_error!)),
        TextButton(onPressed: _load, child: const Text('Coba lagi')),
      ]);
    } else {
      final d = _d!;
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rincian skor', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (!d.sufficient)
            Text('Data belum memadai: baru ${d.sampleCount} dari ${d.minSamples} '
                'pengukuran valid yang dibutuhkan.')
          else
            for (final k in _labels.keys) _bar(k, d),
          const SizedBox(height: 8),
          Text(
            '${d.sampleCount} pengukuran, ${d.outletReports} laporan stopkontak, '
            '${d.crowdReports} laporan keramaian'
            '${d.outliersDropped > 0 ? ', ${d.outliersDropped} nilai ekstrem diabaikan' : ''}.',
            style: t.bodySmall,
          ),
        ],
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }

  Widget _bar(String key, ScoreDetail d) {
    final v = d.components[key];
    final w = d.weightsUsed[key];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(_labels[key]!)),
            Text(v == null ? 'belum ada data' : '${v.toStringAsFixed(1)} / 10'),
          ]),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: v == null ? 0 : (v / 10).clamp(0.0, 1.0)),
          if (w != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('bobot ${(w * 100).round()}%',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
        ],
      ),
    );
  }
}
