import 'package:flutter/material.dart';
import '../models/place.dart';
import '../services/auth_service.dart';
import '../services/place_service.dart';

/// Admin mengoreksi data tempat: nama, alamat, lokasi (koordinat), radius, jam, deskripsi.
/// Pop(true) bila tersimpan.
class AdminPlaceEditScreen extends StatefulWidget {
  final Place place;
  const AdminPlaceEditScreen({super.key, required this.place});

  @override
  State<AdminPlaceEditScreen> createState() => _AdminPlaceEditScreenState();
}

class _AdminPlaceEditScreenState extends State<AdminPlaceEditScreen> {
  final _service = PlaceService();
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _desc;
  late final TextEditingController _lat;
  late final TextEditingController _lng;
  late final TextEditingController _radius;
  String? _open;
  String? _close;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.place;
    _name = TextEditingController(text: p.name);
    _address = TextEditingController(text: p.address);
    _desc = TextEditingController(text: p.description ?? '');
    _lat = TextEditingController(text: p.latitude.toString());
    _lng = TextEditingController(text: p.longitude.toString());
    _radius = TextEditingController(text: p.radiusM.toString());
    _open = p.openTime;
    _close = p.closeTime;
  }

  @override
  void dispose() {
    for (final c in [_name, _address, _desc, _lat, _lng, _radius]) {
      c.dispose();
    }
    super.dispose();
  }

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pick(bool isOpen) async {
    final cur = (isOpen ? _open : _close) ?? (isOpen ? '08:00' : '22:00');
    final parts = cur.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    );
    if (t == null) return;
    setState(() => isOpen ? _open = _fmt(t) : _close = _fmt(t));
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _save() async {
    final lat = double.tryParse(_lat.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lng.text.trim().replaceAll(',', '.'));
    final radius = int.tryParse(_radius.text.trim());
    if (lat == null || lng == null) {
      _snack('Latitude dan longitude harus berupa angka');
      return;
    }
    if (radius == null) {
      _snack('Radius harus bilangan bulat (20-1000 meter)');
      return;
    }
    setState(() => _saving = true);
    try {
      await _service.update(widget.place.id, {
        'name': _name.text.trim(),
        'address': _address.text.trim(),
        'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        'latitude': lat,
        'longitude': lng,
        'validation_radius_m': radius,
        'open_time': _open,
        'close_time': _close,
      });
      if (!mounted) return;
      _snack('Data tempat diperbarui');
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _timeTile(String label, String? value, bool isOpen) => Expanded(
        child: OutlinedButton.icon(
          onPressed: () => _pick(isOpen),
          icon: const Icon(Icons.schedule),
          label: Text('$label: ${value ?? '-'}'),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const numKb = TextInputType.numberWithOptions(decimal: true, signed: true);
    return Scaffold(
      appBar: AppBar(title: const Text('Edit data tempat')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Nama tempat'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _address,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Alamat'),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _lat,
              keyboardType: numKb,
              decoration: const InputDecoration(labelText: 'Latitude'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _lng,
              keyboardType: numKb,
              decoration: const InputDecoration(labelText: 'Longitude'),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: _radius,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Radius pengukuran (meter, 20-1000)'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _desc,
          maxLines: 4,
          maxLength: 1000,
          decoration: const InputDecoration(labelText: 'Deskripsi (opsional)'),
        ),
        const SizedBox(height: 8),
        Row(children: [
          _timeTile('Buka', _open, true),
          const SizedBox(width: 12),
          _timeTile('Tutup', _close, false),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => setState(() {
              _open = null;
              _close = null;
            }),
            child: const Text('Kosongkan jam'),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Simpan'),
        ),
      ]),
    );
  }
}
