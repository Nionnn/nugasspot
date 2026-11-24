import 'dart:async';
import 'package:flutter/material.dart';
import '../models/place.dart';
import '../services/auth_service.dart';
import '../services/place_service.dart';
import '../widgets/place_views.dart';
import 'login_screen.dart';
import 'add_place_screen.dart';
import 'place_detail_screen.dart';
import 'favorites_screen.dart';
import 'admin_screen.dart';
import 'owner_screen.dart';
import '../services/favorite_service.dart';

class HomeScreen extends StatefulWidget {
  final AppUser user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _service = PlaceService();
  final _search = TextEditingController();
  Timer? _debounce;

  List<Place> _places = [];
  bool _loading = true;
  String? _error;
  double? _minScore;
  String _sort = 'name';
  final _favService = FavoriteService();
  Set<int> _favIds = {};
  bool get _isStudent => widget.user.role == 'student';

  @override
  void initState() {
    super.initState();
    _load();
    _loadFavs();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _service.list(
        q: _search.text.trim(),
        minScore: _minScore,
        sort: _sort,
      );
      if (!mounted) return;
      setState(() => _places = items);
    } on UnauthorizedException {
      await _logout();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _openFavorites() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => FavoritesScreen(user: widget.user)),
    );
    _loadFavs();
  }

  Future<void> _openAdmin() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AdminScreen(user: widget.user)),
    );
    _load(); // status tempat bisa berubah dari layar admin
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
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AddPlaceScreen()),
    );
    if (added == true) _load();
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  void _setMinScore(double? v) {
    setState(() => _minScore = v);
    _load();
  }

  void _setSort(String v) {
    setState(() => _sort = v);
    _load();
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
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 16),
              FilledButton(onPressed: _load, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    }
    return TabBarView(
      children: [
        PlaceListView(
          places: _places,
          onTap: _openDetail,
          onRefresh: _load,
          favoriteIds: _isStudent ? _favIds : null,
          onToggleFavorite: _isStudent ? _toggleFav : null,
        ),
        PlaceMapView(places: _places, onTap: _openDetail),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _openAdd,
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Tambah tempat'),
        ),
        appBar: AppBar(
          title: const Text('NugasSpot'),
          actions: [
            if (widget.user.role == 'owner')
              IconButton(
                tooltip: 'Dashboard pemilik',
                icon: const Icon(Icons.storefront_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => OwnerScreen(user: widget.user)),
                ),
              ),
            if (widget.user.role == 'admin')
              IconButton(
                tooltip: 'Moderasi admin',
                icon: const Icon(Icons.admin_panel_settings_outlined),
                onPressed: _openAdmin,
              ),
            if (_isStudent)
              IconButton(
                tooltip: 'Favorit saya',
                icon: const Icon(Icons.favorite_border),
                onPressed: _openFavorites,
              ),
            IconButton(
              tooltip: 'Keluar',
              icon: const Icon(Icons.logout),
              onPressed: _logout,
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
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
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final o in const [
                    (null, 'Semua skor'),
                    (6.0, 'Skor 6 ke atas'),
                    (8.0, 'Skor 8 ke atas'),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      child: ChoiceChip(
                        label: Text(o.$2),
                        selected: _minScore == o.$1,
                        onSelected: (_) => _setMinScore(o.$1),
                      ),
                    ),
                  const SizedBox(width: 8),
                  for (final o in const [('name', 'Urut nama'), ('score', 'Urut skor')])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      child: ChoiceChip(
                        label: Text(o.$2),
                        selected: _sort == o.$1,
                        onSelected: (_) => _setSort(o.$1),
                      ),
                    ),
                ],
              ),
            ),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            const TabBar(tabs: [Tab(text: 'Daftar'), Tab(text: 'Peta')]),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }
}
