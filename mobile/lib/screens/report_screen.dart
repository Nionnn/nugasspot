import 'package:flutter/material.dart';
import '../models/place.dart';
import '../services/auth_service.dart' show ApiException;
import '../services/location_service.dart';
import '../services/report_service.dart';

/// Form laporan fasilitas. Menutup dengan pesan sukses (String) bila terkirim.
class ReportScreen extends StatefulWidget {
  final Place place;
  const ReportScreen({super.key, required this.place});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  static const _options = {
    'outlets': ['Tidak ada', 'Sedikit', 'Banyak'],
    'crowd': ['Sepi', 'Sedang', 'Ramai'],
  };

  String _type = 'outlets';
  int? _value;
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _submit() async {
    if (_value == null) {
      _snack('Pilih salah satu nilai dulu');
      return;
    }
    setState(() => _busy = true);
    try {
      final pos = await LocationService().current();
      final msg = await ReportService().submit(
        placeId: widget.place.id,
        type: _type,
        value: _value!,
        note: _note.text,
        latitude: pos.latitude,
        longitude: pos.longitude,
        accuracyM: pos.accuracy,
      );
      if (!mounted) return;
      Navigator.of(context).pop(msg);
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = _options[_type]!;
    return Scaffold(
      appBar: AppBar(title: const Text('Laporkan fasilitas')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(widget.place.name, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Anda harus berada dalam ${widget.place.radiusM} meter dari tempat ini.'),
          const SizedBox(height: 20),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'outlets', label: Text('Stopkontak')),
              ButtonSegment(value: 'crowd', label: Text('Keramaian')),
            ],
            selected: {_type},
            onSelectionChanged: _busy
                ? null
                : (s) => setState(() {
                      _type = s.first;
                      _value = null;
                    }),
          ),
          const SizedBox(height: 16),
          SegmentedButton<int>(
            emptySelectionAllowed: true,
            segments: [
              for (var i = 0; i < 3; i++) ButtonSegment(value: i + 1, label: Text(labels[i])),
            ],
            selected: _value == null ? <int>{} : {_value!},
            onSelectionChanged: _busy ? null : (s) => setState(() => _value = s.isEmpty ? null : s.first),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            maxLength: 255,
            enabled: !_busy,
            decoration: const InputDecoration(
              labelText: 'Catatan (opsional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Kirim laporan'),
          ),
        ],
      ),
    );
  }
}
