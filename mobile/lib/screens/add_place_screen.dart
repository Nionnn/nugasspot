import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/place_service.dart';

class AddPlaceScreen extends StatefulWidget {
  const AddPlaceScreen({super.key});

  @override
  State<AddPlaceScreen> createState() => _AddPlaceScreenState();
}

class _AddPlaceScreenState extends State<AddPlaceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = PlaceService();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _desc = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _open = TextEditingController();
  final _close = TextEditingController();
  bool _busy = false;

  static final _timeRe = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  @override
  void dispose() {
    for (final c in [_name, _address, _desc, _lat, _lng, _open, _close]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

  String? _timeValidator(String? v) {
    if (v == null || v.trim().isEmpty) return null; // opsional
    return _timeRe.hasMatch(v.trim()) ? null : 'Format HH:MM';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final payload = <String, dynamic>{
      'name': _name.text.trim(),
      'address': _address.text.trim(),
      'latitude': _num(_lat.text),
      'longitude': _num(_lng.text),
      if (_desc.text.trim().isNotEmpty) 'description': _desc.text.trim(),
      if (_open.text.trim().isNotEmpty) 'open_time': _open.text.trim(),
      if (_close.text.trim().isNotEmpty) 'close_time': _close.text.trim(),
    };
    try {
      await _service.create(payload);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Tempat terkirim dan menunggu verifikasi admin'),
      ));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah tempat')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nama tempat'),
              validator: (v) {
                final n = v?.trim().length ?? 0;
                return n < 3 || n > 150 ? 'Nama harus 3-150 karakter' : null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              decoration: const InputDecoration(labelText: 'Alamat'),
              validator: (v) {
                final n = v?.trim().length ?? 0;
                return n < 5 || n > 255 ? 'Alamat harus 5-255 karakter' : null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _desc,
              maxLines: 3,
              maxLength: 2000,
              decoration:
                  const InputDecoration(labelText: 'Deskripsi (opsional)'),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _lat,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: const InputDecoration(
                        labelText: 'Latitude', hintText: '-7.2575'),
                    validator: (v) {
                      final n = _num(v ?? '');
                      return n == null || n < -90 || n > 90
                          ? 'Angka -90 s/d 90'
                          : null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _lng,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: const InputDecoration(
                        labelText: 'Longitude', hintText: '112.7521'),
                    validator: (v) {
                      final n = _num(v ?? '');
                      return n == null || n < -180 || n > 180
                          ? 'Angka -180 s/d 180'
                          : null;
                    },
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6, bottom: 12),
              child: Text(
                'Tip: klik kanan lokasi di Google Maps, lalu salin angka koordinatnya.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _open,
                    decoration: const InputDecoration(
                        labelText: 'Jam buka (opsional)', hintText: '08:00'),
                    validator: _timeValidator,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _close,
                    decoration: const InputDecoration(
                        labelText: 'Jam tutup (opsional)', hintText: '22:00'),
                    validator: _timeValidator,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Kirim'),
            ),
          ],
        ),
      ),
    );
  }
}
