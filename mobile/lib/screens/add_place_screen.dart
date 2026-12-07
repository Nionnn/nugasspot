import 'package:flutter/material.dart';
import '../services/address_service.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/place_service.dart';

class AddPlaceScreen extends StatefulWidget {
  const AddPlaceScreen({super.key});

  @override
  State<AddPlaceScreen> createState() => _AddPlaceScreenState();
}

class _AddPlaceScreenState extends State<AddPlaceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = PlaceService();
  final _locationService = LocationService();
  final _addressService = AddressService();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _desc = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _open = TextEditingController();
  final _close = TextEditingController();
  bool _busy = false;

  bool _locating = false;
  bool _addressFilled = false; // alamat saat ini berasal dari GPS, bukan ketikan
  String? _addressNote;
  double? _accuracy; // akurasi GPS (m); null bila koordinat diisi manual
  String? _locationError;

  static final _timeRe = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  @override
  void dispose() {
    for (final c in [_name, _address, _desc, _lat, _lng, _open, _close]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

  bool get _hasLocation {
    final lat = _num(_lat.text);
    final lng = _num(_lng.text);
    return lat != null && lng != null;
  }

  String? _timeValidator(String? v) {
    if (v == null || v.trim().isEmpty) return null; // opsional
    return _timeRe.hasMatch(v.trim()) ? null : 'Format HH:MM';
  }

  /// Mengisi koordinat dari GPS perangkat, supaya pengguna tidak perlu tahu
  /// apa itu latitude dan longitude.
  Future<void> _useMyLocation() async {
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final pos = await _locationService.current();
      if (!mounted) return;
      setState(() {
        _lat.text = pos.latitude.toStringAsFixed(6);
        _lng.text = pos.longitude.toStringAsFixed(6);
        _accuracy = pos.accuracy;
        _addressNote = null;
      });
      await _fillAddress(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() => _locating = false);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationError = 'Lokasi tidak dapat diambil. Coba lagi.';
      });
    }
  }

  /// Mengisi kolom alamat dari koordinat. Alamat yang sudah diketik pengguna
  /// tidak ditimpa; alamat hasil GPS sebelumnya boleh diperbarui.
  Future<void> _fillAddress(double lat, double lng) async {
    final typedByUser = _address.text.trim().isNotEmpty && !_addressFilled;
    if (typedByUser) return;
    final addr = await _addressService.fromCoordinates(lat, lng);
    if (!mounted) return;
    if (addr == null) {
      setState(() => _addressNote =
          'Alamat belum bisa diisi otomatis. Silakan ketik alamat sendiri.');
      return;
    }
    setState(() {
      _address.text = addr;
      _addressFilled = true;
      _addressNote = 'Alamat terisi otomatis, silakan periksa dan perbaiki bila perlu.';
    });
  }

  /// Koordinat wajib ada dan masuk akal, baik dari GPS maupun isian manual.
  bool _checkLocation() {
    final lat = _num(_lat.text);
    final lng = _num(_lng.text);
    final ok = lat != null &&
        lng != null &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180;
    setState(() {
      _locationError = ok
          ? null
          : 'Tentukan lokasi tempat dengan tombol di atas, atau isi koordinat manual.';
    });
    return ok;
  }

  Future<void> _submit() async {
    final formOk = _formKey.currentState!.validate();
    final locationOk = _checkLocation();
    if (!formOk || !locationOk) return;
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

  Widget _manualFields() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextFormField(
            controller: _lat,
            onChanged: (_) => setState(() {
              _accuracy = null;
              _locationError = null;
            }),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true, signed: true),
            decoration:
                const InputDecoration(labelText: 'Latitude', hintText: '-7.2575'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextFormField(
            controller: _lng,
            onChanged: (_) => setState(() {
              _accuracy = null;
              _locationError = null;
            }),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true, signed: true),
            decoration: const InputDecoration(
                labelText: 'Longitude', hintText: '112.7521'),
          ),
        ),
      ],
    );
  }

  Widget _locationCard() {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final has = _hasLocation;
    final acc = _accuracy;
    final weak = acc != null && acc > 50;
    final warnColor = Colors.orange.shade800;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _locationError != null ? scheme.error : scheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Lokasi tempat',
              style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'Berdirilah di tempat ini lalu tekan tombol di bawah. Titik ini dipakai '
            'untuk memastikan pengukuran dilakukan di tempat yang benar.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 12),
          if (has) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  weak ? Icons.warning_amber_rounded : Icons.check_circle,
                  size: 18,
                  color: weak ? warnColor : scheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    acc != null
                        ? 'Lokasi terisi (akurasi sekitar ${acc.round()} m)'
                        : 'Koordinat terisi manual',
                    style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            if (weak)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 26),
                child: Text(
                  'Akurasi rendah. Pindah ke area terbuka lalu perbarui lokasi.',
                  style: text.bodySmall?.copyWith(color: warnColor),
                ),
              ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _locating ? null : _useMyLocation,
              icon: _locating
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
              label: Text(
                _locating
                    ? 'Mencari lokasi…'
                    : has
                        ? 'Perbarui lokasi saya'
                        : 'Gunakan lokasi saya saat ini',
              ),
            ),
          ),
          if (_locationError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _locationError!,
                style: text.bodySmall?.copyWith(color: scheme.error),
              ),
            ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 4),
              title: Text('Isi koordinat manual', style: text.bodySmall),
              children: [
                _manualFields(),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Untuk pengguna lanjutan: tekan lama lokasi di peta, lalu salin angka koordinatnya.',
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
              onChanged: (_) => _addressFilled = false,
              decoration: InputDecoration(
                labelText: 'Alamat',
                helperText: _addressNote,
                helperMaxLines: 2,
              ),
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
            _locationCard(),
            const SizedBox(height: 16),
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
