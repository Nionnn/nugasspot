import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/claim_service.dart';
import 'claim_place_screen.dart';
import 'owner_place_edit_screen.dart';
import 'place_detail_screen.dart';

/// Chip status klaim (dipakai juga oleh tab Klaim admin).
class ClaimStatusChip extends StatelessWidget {
  final ClaimItem claim;
  const ClaimStatusChip({super.key, required this.claim});

  @override
  Widget build(BuildContext context) {
    final color = switch (claim.status) {
      'approved' => Colors.green,
      'rejected' => Colors.red,
      _ => Colors.orange,
    };
    return Chip(
      label: Text(claim.statusLabel, style: TextStyle(color: color.shade800, fontSize: 12)),
      backgroundColor: color.withValues(alpha: 0.12),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

/// Dashboard pemilik tempat + daftar klaim saya.
class OwnerScreen extends StatefulWidget {
  final AppUser user;
  const OwnerScreen({super.key, required this.user});

  @override
  State<OwnerScreen> createState() => _OwnerScreenState();
}

class _OwnerScreenState extends State<OwnerScreen> {
  final _service = ClaimService();
  OwnerDashboard? _dash;
  List<ClaimItem> _claims = [];
  bool _loading = true;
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
      final d = await _service.dashboard();
      final c = await _service.myClaims();
      if (mounted) {
        setState(() {
          _dash = d;
          _claims = c;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _newClaim() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const ClaimPlaceScreen()),
    );
    if (ok == true) _load();
  }

  Widget _wrap(List<Widget> children) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: children),
    );
  }

  Widget _stat(String label, int value) => Expanded(
        child: Column(
          children: [
            Text('$value', style: Theme.of(context).textTheme.headlineSmall),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );

  Widget _dashboardTab() {
    final d = _dash;
    if (d == null) return _wrap(const []);
    return _wrap([
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(children: [
            _stat('Tempat', d.places.length),
            _stat('Pengukuran', d.totalMeasurements),
            _stat('Laporan', d.totalReports),
            _stat('Favorit', d.totalFavorites),
          ]),
        ),
      ),
      if (d.places.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Belum ada tempat milik Anda. Ajukan klaim lewat tombol "Klaim tempat"; '
            'tempat muncul di sini setelah disetujui admin.',
            textAlign: TextAlign.center,
          ),
        ),
      for (final p in d.places)
        Card(
          child: ListTile(
            title: Text(p.name),
            subtitle: Text(
              '${p.address}\n${p.measurementCount} pengukuran • ${p.reportCount} laporan • ${p.favoriteCount} favorit',
            ),
            isThreeLine: true,
            leading: IconButton(
              tooltip: 'Edit info tempat',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => OwnerPlaceEditScreen(placeId: p.id, name: p.name)),
              ),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(p.score == null ? '-' : p.score!.toStringAsFixed(1),
                    style: Theme.of(context).textTheme.titleLarge),
                const Text('skor', style: TextStyle(fontSize: 11)),
              ],
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => PlaceDetailScreen(placeId: p.id, user: widget.user)),
            ),
          ),
        ),
    ]);
  }

  Widget _claimsTab() => _wrap([
        if (_claims.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Belum ada klaim.', textAlign: TextAlign.center),
          ),
        for (final c in _claims)
          Card(
            child: ListTile(
              title: Text(c.placeName),
              subtitle: Text(
                c.adminNote != null && c.adminNote!.isNotEmpty
                    ? 'Catatan admin: ${c.adminNote}'
                    : c.evidence,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: ClaimStatusChip(claim: c),
            ),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Dashboard pemilik'),
          bottom: const TabBar(tabs: [Tab(text: 'Tempat saya'), Tab(text: 'Klaim saya')]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _newClaim,
          icon: const Icon(Icons.add_business_outlined),
          label: const Text('Klaim tempat'),
        ),
        body: TabBarView(children: [_dashboardTab(), _claimsTab()]),
      ),
    );
  }
}
