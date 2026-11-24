import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/owner_place_service.dart';

/// Owner mengedit deskripsi dan jam operasional tempat miliknya. Pop(true) bila tersimpan.
class OwnerPlaceEditScreen extends StatefulWidget {
  final int placeId;
  final String name;
  const OwnerPlaceEditScreen({super.key, required this.placeId, required this.name});

  @override
  State<OwnerPlaceEditScreen> createState() => _OwnerPlaceEditScreenState();
}

class _OwnerPlaceEditScreenState extends State<OwnerPlaceEditScreen> {
  final _service = OwnerPlaceService();
  final _desc = TextEditingController();
  String? _open;
  String? _close;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final info = await _service.get(widget.placeId);
      if (mounted) {
        setState(() {
          _desc.text = info.description ?? '';
          _open = info.openTime;
          _close = info.closeTime;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _service.update(
        widget.placeId,
        description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        openTime: _open,
        closeTime: _close,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Info tempat diperbarui')),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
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
    return Scaffold(
      appBar: AppBar(title: Text('Edit ${widget.name}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _load, child: const Text('Coba lagi')),
                  ]),
                )
              : ListView(padding: const EdgeInsets.all(16), children: [
                  TextField(
                    controller: _desc,
                    maxLines: 5,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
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
                  const Text(
                    'Nama, alamat, dan lokasi tempat hanya bisa diubah admin.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 16),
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
