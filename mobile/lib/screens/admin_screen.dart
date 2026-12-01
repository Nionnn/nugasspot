import 'package:flutter/material.dart';
import '../models/place.dart';
import '../services/admin_service.dart';
import '../services/auth_service.dart';
import '../widgets/place_views.dart';
import 'place_detail_screen.dart';
import 'admin_claims_tab.dart';

/// Moderasi admin: tempat menunggu verifikasi dan laporan pengguna.
class AdminScreen extends StatefulWidget {
  final AppUser user;

  /// Dipanggil setiap kali daftar tempat menunggu selesai dimuat,
  /// supaya titik merah di navigasi bawah ikut diperbarui.
  final ValueChanged<int>? onPendingChanged;
  const AdminScreen({super.key, required this.user, this.onPendingChanged});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _service = AdminService();
  List<Place> _places = [];
  List<AdminReport> _reports = [];
  String _reportFilter = 'active';
  bool _loadingPlaces = true;
  bool _loadingReports = true;
  String? _placesError;
  String? _reportsError;

  @override
  void initState() {
    super.initState();
    _loadPlaces();
    _loadReports();
  }

  Future<void> _loadPlaces() async {
    setState(() {
      _loadingPlaces = true;
      _placesError = null;
    });
    try {
      final items = await _service.pendingPlaces();
      if (mounted) setState(() => _places = items);
      widget.onPendingChanged?.call(items.length);
    } on ApiException catch (e) {
      if (mounted) setState(() => _placesError = e.message);
    } finally {
      if (mounted) setState(() => _loadingPlaces = false);
    }
  }

  Future<void> _loadReports() async {
    setState(() {
      _loadingReports = true;
      _reportsError = null;
    });
    try {
      final items = await _service.reports(_reportFilter);
      if (mounted) setState(() => _reports = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _reportsError = e.message);
    } finally {
      if (mounted) setState(() => _loadingReports = false);
    }
  }

  Future<void> _openPlace(Place p) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PlaceDetailScreen(placeId: p.id, user: widget.user)),
    );
    _loadPlaces(); // status bisa berubah (diverifikasi/ditolak)
  }

  Future<void> _moderate(AdminReport r) async {
    final target = r.removed ? 'active' : 'removed';
    try {
      await _service.moderate(r.id, target);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(r.removed ? 'Laporan dipulihkan' : 'Laporan dihapus')),
      );
      _loadReports();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget _error(String msg, VoidCallback retry) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(msg, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: retry, child: const Text('Coba lagi')),
          ]),
        ),
      );

  Widget _placesTab() {
    if (_loadingPlaces && _places.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_placesError != null) return _error(_placesError!, _loadPlaces);
    return RefreshIndicator(
      onRefresh: _loadPlaces,
      child: _places.isEmpty
          ? ListView(children: const [
              Padding(padding: EdgeInsets.all(32), child: Text('Tidak ada tempat yang menunggu verifikasi.')),
            ])
          : ListView.separated(
              itemCount: _places.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final p = _places[i];
                return ListTile(
                  leading: ScoreBadge(place: p),
                  title: Text(p.name),
                  subtitle: Text(p.address, maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openPlace(p),
                );
              },
            ),
    );
  }

  Widget _reportsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Row(children: [
            for (final o in const [('active', 'Aktif'), ('removed', 'Dihapus'), ('all', 'Semua')])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(o.$2),
                  selected: _reportFilter == o.$1,
                  onSelected: (_) {
                    setState(() => _reportFilter = o.$1);
                    _loadReports();
                  },
                ),
              ),
          ]),
        ),
        Expanded(
          child: _loadingReports && _reports.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : _reportsError != null
                  ? _error(_reportsError!, _loadReports)
                  : RefreshIndicator(
                      onRefresh: _loadReports,
                      child: _reports.isEmpty
                          ? ListView(children: const [
                              Padding(padding: EdgeInsets.all(32), child: Text('Belum ada laporan.')),
                            ])
                          : ListView.separated(
                              itemCount: _reports.length,
                              separatorBuilder: (_, _) => const Divider(height: 1),
                              itemBuilder: (context, i) => _reportTile(_reports[i]),
                            ),
                    ),
        ),
      ],
    );
  }

  Widget _reportTile(AdminReport r) {
    final lines = <String>[
      '${r.placeName} • oleh ${r.userName}',
      if (r.note != null && r.note!.isNotEmpty) '"${r.note}"',
      if (r.outOfRadius) 'Di luar radius (${r.distanceM.round()} m): tidak dihitung ke skor',
      if (r.removed) 'Sudah dihapus moderator',
    ];
    return ListTile(
      isThreeLine: lines.length > 1,
      title: Text('${r.typeLabel}: ${r.valueLabel}'),
      subtitle: Text(lines.join('\n')),
      trailing: TextButton(
        onPressed: () => _moderate(r),
        child: Text(r.removed ? 'Pulihkan' : 'Hapus'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Moderasi admin'),
          // Warna tab diatur eksplisit: latar app bar tosca, jadi label harus putih.
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            dividerColor: Colors.transparent,
            labelStyle: TextStyle(fontWeight: FontWeight.w700),
            tabs: [Tab(text: 'Tempat menunggu'), Tab(text: 'Laporan'), Tab(text: 'Klaim')],
          ),
        ),
        body: TabBarView(children: [_placesTab(), _reportsTab(), const AdminClaimsTab()]),
      ),
    );
  }
}
