import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/claim_service.dart';
import 'owner_screen.dart' show ClaimStatusChip;

/// Tab "Klaim" di layar admin: setujui/tolak klaim tempat dari pemilik.
class AdminClaimsTab extends StatefulWidget {
  const AdminClaimsTab({super.key});

  @override
  State<AdminClaimsTab> createState() => _AdminClaimsTabState();
}

class _AdminClaimsTabState extends State<AdminClaimsTab> {
  final _service = ClaimService();
  List<ClaimItem> _items = [];
  String _filter = 'pending';
  bool _loading = true;
  String? _error;

  static const _filters = {
    'pending': 'Menunggu',
    'approved': 'Disetujui',
    'rejected': 'Ditolak',
    'all': 'Semua',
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
      final items = await _service.adminClaims(_filter);
      if (mounted) setState(() => _items = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _approve(ClaimItem c) async {
    try {
      await _service.decide(c.id, 'approve');
      _snack('Klaim disetujui');
      _load();
    } on ApiException catch (e) {
      _snack(e.message);
      _load();
    }
  }

  Future<void> _reject(ClaimItem c) async {
    final ctrl = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tolak klaim'),
        content: TextField(
          controller: ctrl,
          maxLength: 255,
          decoration: const InputDecoration(labelText: 'Alasan (opsional)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Tolak')),
        ],
      ),
    );
    if (note == null) return;
    try {
      await _service.decide(c.id, 'reject', note: note);
      _snack('Klaim ditolak');
      _load();
    } on ApiException catch (e) {
      _snack(e.message);
      _load();
    }
  }

  Widget _tile(ClaimItem c) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                    child: Text(c.placeName,
                        style: Theme.of(context).textTheme.titleMedium)),
                ClaimStatusChip(claim: c),
              ]),
              const SizedBox(height: 4),
              Text('${c.ownerName ?? '-'} • ${c.ownerEmail ?? '-'}',
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              Text(c.evidence),
              if (c.adminNote != null && c.adminNote!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('Catatan: ${c.adminNote}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
              if (c.pending)
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  TextButton(onPressed: () => _reject(c), child: const Text('Tolak')),
                  FilledButton(onPressed: () => _approve(c), child: const Text('Setujui')),
                ]),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [
          for (final e in _filters.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(e.value),
                selected: _filter == e.key,
                onSelected: (_) {
                  setState(() => _filter = e.key);
                  _load();
                },
              ),
            ),
        ]),
      ),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: const Text('Coba lagi')),
                    ]),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _items.isEmpty
                        ? ListView(children: const [
                            Padding(
                                padding: EdgeInsets.all(32),
                                child: Text('Tidak ada klaim.', textAlign: TextAlign.center)),
                          ])
                        : ListView(children: _items.map(_tile).toList()),
                  ),
      ),
    ]);
  }
}
