import 'package:flutter/material.dart';
import '../models/place.dart';
import '../services/auth_service.dart';
import '../services/favorite_service.dart';
import '../widgets/place_views.dart';
import 'place_detail_screen.dart';

class FavoritesScreen extends StatefulWidget {
  final AppUser user;
  const FavoritesScreen({super.key, required this.user});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final _service = FavoriteService();
  List<Place> _places = [];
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
      final items = await _service.list();
      if (mounted) setState(() => _places = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _remove(Place p) async {
    final index = _places.indexWhere((x) => x.id == p.id);
    setState(() => _places = [..._places]..removeWhere((x) => x.id == p.id));
    try {
      await _service.set(p.id, false);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _places = [..._places]..insert(index.clamp(0, _places.length), p));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _open(Place p) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PlaceDetailScreen(placeId: p.id, user: widget.user)),
    );
    _load(); // status favorit bisa berubah di halaman detail
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading && _places.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: _load, child: const Text('Coba lagi')),
          ]),
        ),
      );
    } else if (_places.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: const [
          Padding(
            padding: EdgeInsets.all(32),
            child: Text('Belum ada favorit. Ketuk ikon hati pada sebuah tempat untuk menyimpannya.'),
          ),
        ]),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView.separated(
          itemCount: _places.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final p = _places[i];
            return ListTile(
              leading: ScoreBadge(place: p),
              title: Text(p.name),
              subtitle: Text(p.address, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: IconButton(
                tooltip: 'Hapus dari favorit',
                icon: const Icon(Icons.favorite, color: Colors.red),
                onPressed: () => _remove(p),
              ),
              onTap: () => _open(p),
            );
          },
        ),
      );
    }
    return Scaffold(appBar: AppBar(title: const Text('Favorit saya')), body: body);
  }
}
