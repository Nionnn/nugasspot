import 'dart:async';

import 'package:flutter/material.dart';
import '../models/place.dart';
import '../services/auth_service.dart';
import '../services/claim_service.dart';

/// Pilih tempat lalu ajukan klaim dengan bukti kepemilikan. Pop(true) bila berhasil.
class ClaimPlaceScreen extends StatefulWidget {
  const ClaimPlaceScreen({super.key});

  @override
  State<ClaimPlaceScreen> createState() => _ClaimPlaceScreenState();
}

class _ClaimPlaceScreenState extends State<ClaimPlaceScreen> {
  final _service = ClaimService();
  List<Place> _places = [];
  String _query = '';
  bool _loading = true;
  String? _error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load({bool showSpinner = true}) async {
    setState(() {
      if (showSpinner) _loading = true;
      _error = null;
    });
    try {
      final items = await _service.places(query: _query);
      if (mounted) setState(() => _places = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String?> _askEvidence(Place p) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Klaim ${p.name}'),
        content: TextField(
          controller: c,
          maxLines: 4,
          maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'Bukti kepemilikan',
            hintText: 'Contoh: NIB, nama usaha, kontak, atau tautan media sosial resmi',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Ajukan')),
        ],
      ),
    );
  }

  Future<void> _claim(Place p) async {
    final evidence = await _askEvidence(p);
    if (evidence == null) return;
    try {
      await _service.claimPlace(p.id, evidence);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Klaim diajukan, menunggu persetujuan admin')),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Pencarian dilakukan di server (nama atau alamat), bukan hanya di 50 tempat pertama.
    final shown = _places;
    return Scaffold(
      appBar: AppBar(title: const Text('Klaim tempat')),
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
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Cari nama tempat',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) {
                        _query = v;
                        _debounce?.cancel();
                        _debounce = Timer(const Duration(milliseconds: 400),
                            () => _load(showSpinner: false));
                      },
                    ),
                  ),
                  Expanded(
                    child: shown.isEmpty
                        ? const Center(child: Text('Tempat tidak ditemukan.'))
                        : ListView.separated(
                            itemCount: shown.length,
                            separatorBuilder: (_, _) => const Divider(height: 1),
                            itemBuilder: (_, i) => ListTile(
                              title: Text(shown[i].name),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _claim(shown[i]),
                            ),
                          ),
                  ),
                ]),
    );
  }
}
