import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../models/place.dart';
import '../services/auth_service.dart';
import '../services/place_service.dart';
import '../services/favorite_service.dart';
import '../widgets/place_views.dart';
import '../widgets/nugas_logo.dart';
import '../widgets/role_badge.dart';
import 'login_screen.dart';
import 'add_place_screen.dart';
import 'place_detail_screen.dart';

/// Tab "Tempat": daftar + peta, pencarian, filter, urutan.
/// (Isi lama HomeScreen; navigasi antar fitur sekarang ada di bar bawah.)
class PlacesTab extends StatefulWidget {
  final AppUser user;

  /// Dinaikkan oleh HomeScreen setiap kali tab ini dipilih lagi.
  final ValueListenable<int>? refresh;
  const PlacesTab({super.key, required this.user, this.refresh});

  @override
  State<PlacesTab> createState() => _PlacesTabState();
}

class _PlacesTabState extends State<PlacesTab> {
  static const _pageSize = 50;

  final _service = PlaceService();
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  List<Place> _places = [];
  int _page = 1;
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  int _gen = 0; // penanda permintaan; hasil permintaan lama diabaikan
  String? _error;
  double? _minScore;
  double? _maxScore;
  double? _radiusKm;
  Position? _pos;
  String _sort = 'name';
  int _view = 0; // 0 = daftar, 1 = peta
  final _favService = FavoriteService();
  Set<int> _favIds = {};
  bool get _isStudent => widget.user.role == 'student';
  bool get _hasMore => _places.length < _total;

  int get _activeFilters =>
      ((_minScore != null || _maxScore != null) ? 1 : 0) +
      (_radiusKm != null ? 1 : 0);

  @override
  void initState() {
    super.initState();
    widget.refresh?.addListener(_onExternalRefresh);
    _load();
    _loadFavs();
  }

  @override
  void dispose() {
    widget.refresh?.removeListener(_onExternalRefresh);
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onExternalRefresh() {
    _load();
    _loadFavs();
  }

  Future<({List<Place> items, int total})> _fetch(int page) {
    return _service.listPage(
      q: _search.text.trim(),
      minScore: _minScore,
      maxScore: _maxScore,
      lat: _radiusKm != null ? _pos?.latitude : null,
      lng: _radiusKm != null ? _pos?.longitude : null,
      radiusKm: _pos != null ? _radiusKm : null,
      sort: _sort,
      page: page,
      limit: _pageSize,
    );
  }

  /// Muat ulang dari halaman pertama.
  Future<void> _load({bool toTop = false}) async {
    final gen = ++_gen;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    try {
      final r = await _fetch(1);
      if (!mounted || gen != _gen) return;
      setState(() {
        _places = r.items;
        _total = r.total;
        _page = 1;
      });
      if (toTop && _scroll.hasClients) _scroll.jumpTo(0);
      if (_view == 1) _loadAllForMap();
    } on UnauthorizedException {
      await _logout();
    } on ApiException catch (e) {
      if (mounted && gen == _gen) setState(() => _error = e.message);
    } finally {
      if (mounted && gen == _gen) setState(() => _loading = false);
    }
  }

  /// Tambahkan halaman berikutnya ke daftar yang sudah ada.
  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    final gen = _gen;
    setState(() => _loadingMore = true);
    try {
      final r = await _fetch(_page + 1);
      if (!mounted || gen != _gen) return;
      final known = _places.map((p) => p.id).toSet();
      setState(() {
        _places = [..._places, ...r.items.where((p) => !known.contains(p.id))];
        _total = r.total;
        _page += 1;
      });
    } on UnauthorizedException {
      await _logout();
    } on ApiException catch (e) {
      if (mounted && gen == _gen) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted && gen == _gen) setState(() => _loadingMore = false);
    }
  }

  /// Peta perlu semua tempat: muat sisa halaman di belakang layar.
  Future<void> _loadAllForMap() async {
    while (mounted && _view == 1 && !_loading && _hasMore) {
      final before = _places.length;
      await _loadMore();
      if (_places.length == before) break; // gagal atau tidak ada kemajuan
    }
  }

  Future<void> _loadFavs() async {
    if (!_isStudent) return;
    try {
      final ids = await _favService.ids();
      if (mounted) setState(() => _favIds = ids);
    } catch (_) {
      // hati dibiarkan kosong; daftar tempat tetap tampil
    }
  }

  Future<void> _toggleFav(Place p) async {
    final add = !_favIds.contains(p.id);
    setState(() {
      if (add) {
        _favIds = {..._favIds, p.id};
      } else {
        _favIds = {..._favIds}..remove(p.id);
      }
    });
    try {
      await _favService.set(p.id, add);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (add) {
          _favIds = {..._favIds}..remove(p.id);
        } else {
          _favIds = {..._favIds, p.id};
        }
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _logout() async {
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Future<void> _openDetail(Place p) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlaceDetailScreen(placeId: p.id, user: widget.user),
      ),
    );
    _loadFavs();
    if (changed == true) _load();
  }

  Future<void> _openAdd() async {
    final added = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const AddPlaceScreen()));
    if (added == true) _load();
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => _load(toTop: true),
    );
  }

  void _setSort(String v) {
    setState(() => _sort = v);
    _load(toTop: true);
  }

  Future<Position?> _getPosition() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  String _radiusLabel(double r) =>
      r < 1 ? '${(r * 1000).round()} m' : '${r.round()} km';

  Future<void> _openFilters() async {
    var range = RangeValues(_minScore ?? 0, _maxScore ?? 10);
    var radius = _radiusKm;
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Filter', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 16),
              Text(
                'Skor Nugas: ${range.start.toStringAsFixed(1)} - ${range.end.toStringAsFixed(1)}',
              ),
              RangeSlider(
                values: range,
                min: 0,
                max: 10,
                divisions: 20,
                labels: RangeLabels(
                  range.start.toStringAsFixed(1),
                  range.end.toStringAsFixed(1),
                ),
                onChanged: (v) => setSheet(() => range = v),
              ),
              const SizedBox(height: 8),
              const Text('Jarak dari lokasi Anda'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final r in const <double?>[null, 0.5, 1.0, 3.0, 5.0])
                    ChoiceChip(
                      label: Text(r == null ? 'Semua' : _radiusLabel(r)),
                      selected: radius == r,
                      onSelected: (_) => setSheet(() => radius = r),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setSheet(() {
                        range = const RangeValues(0, 10);
                        radius = null;
                      }),
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Terapkan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (applied != true || !mounted) return;

    if (radius != null) {
      final pos = await _getPosition();
      if (!mounted) return;
      if (pos == null) {
        radius = null;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lokasi tidak tersedia, filter jarak tidak dipakai'),
          ),
        );
      } else {
        _pos = pos;
      }
    }
    setState(() {
      _minScore = range.start > 0 ? range.start : null;
      _maxScore = range.end < 10 ? range.end : null;
      _radiusKm = radius;
    });
    _load(toTop: true);
  }

  Widget _body() {
    if (_loading && _places.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _load, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    }
    if (_view == 1) return PlaceMapView(places: _places, onTap: _openDetail);
    return PlaceListView(
      places: _places,
      onTap: _openDetail,
      onRefresh: _load,
      favoriteIds: _isStudent ? _favIds : null,
      onToggleFavorite: _isStudent ? _toggleFav : null,
      controller: _scroll,
      onLoadMore: _loadMore,
      hasMore: _hasMore,
      loadingMore: _loadingMore,
    );
  }

  Widget _squareButton(ColorScheme scheme, Widget child) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: scheme.outlineVariant),
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      // Disembunyikan di tab Peta supaya tidak menutupi penanda.
      floatingActionButton: _view == 1
          ? null
          : FloatingActionButton.extended(
              onPressed: _openAdd,
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Tambah tempat'),
            ),
      appBar: AppBar(
        title: const NugasTitle(onDark: true),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: RoleBadge(role: widget.user.role, compact: true),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: _onSearchChanged,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: 'Cari nama atau alamat tempat',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Badge(
                  isLabelVisible: _activeFilters > 0,
                  label: Text('$_activeFilters'),
                  child: _squareButton(
                    scheme,
                    IconButton(
                      tooltip: 'Filter',
                      icon: const Icon(Icons.tune),
                      onPressed: _openFilters,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 0,
                        icon: Icon(Icons.view_list_outlined, size: 18),
                        label: Text('Daftar'),
                      ),
                      ButtonSegment(
                        value: 1,
                        icon: Icon(Icons.map_outlined, size: 18),
                        label: Text('Peta'),
                      ),
                    ],
                    selected: {_view},
                    onSelectionChanged: (v) {
                      setState(() => _view = v.first);
                      if (_view == 1) _loadAllForMap();
                    },
                    style: SegmentedButton.styleFrom(
                      backgroundColor: Colors.white,
                      selectedBackgroundColor: scheme.primaryContainer,
                      selectedForegroundColor: scheme.onPrimaryContainer,
                      side: BorderSide(color: scheme.outlineVariant),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _squareButton(
                  scheme,
                  PopupMenuButton<String>(
                    tooltip: 'Urutkan',
                    icon: const Icon(Icons.swap_vert),
                    onSelected: _setSort,
                    itemBuilder: (_) => [
                      CheckedPopupMenuItem(
                        value: 'name',
                        checked: _sort == 'name',
                        child: const Text('Urut nama'),
                      ),
                      CheckedPopupMenuItem(
                        value: 'score',
                        checked: _sort == 'score',
                        child: const Text('Urut skor'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_error == null && _total > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 16, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${_places.length} dari $_total tempat',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ),
          if (_loading || (_loadingMore && _view == 1))
            const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _body()),
        ],
      ),
    );
  }
}
