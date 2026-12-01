import 'package:flutter/material.dart';
import '../services/admin_service.dart';
import '../services/auth_service.dart';
import 'admin_screen.dart';
import 'favorites_screen.dart';
import 'owner_screen.dart';
import 'places_tab.dart';
import 'profile_screen.dart';

class _TabDef {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final Widget Function(Key key) build;

  /// Kalau mengembalikan true, ikon tab diberi titik merah.
  final bool Function()? showDot;
  _TabDef(this.label, this.icon, this.activeIcon, this.build, {this.showDot});
}

/// Kerangka utama setelah login: navigasi bawah yang menyesuaikan role.
/// Nama kelas tetap HomeScreen supaya login/register/gate tidak perlu diubah.
class HomeScreen extends StatefulWidget {
  final AppUser user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  final _visited = <int>{0};
  final _ticks = <int, int>{};
  final _placesRefresh = ValueNotifier<int>(0);
  int _pendingPlaces = 0; // jumlah tempat menunggu verifikasi (khusus admin)

  late final List<_TabDef> _tabs = _buildTabs();

  List<_TabDef> _buildTabs() {
    final user = widget.user;
    final places = _TabDef(
      'Tempat',
      Icons.place_outlined,
      Icons.place,
      (_) => PlacesTab(
        key: const ValueKey('places'),
        user: user,
        refresh: _placesRefresh,
      ),
    );
    final profile = _TabDef(
      'Profil',
      Icons.person_outline,
      Icons.person,
      (k) => ProfileScreen(key: k, user: user),
    );
    switch (user.role) {
      case 'owner':
        return [
          places,
          _TabDef('Tempat saya', Icons.storefront_outlined, Icons.storefront,
              (k) => OwnerScreen(key: k, user: user)),
          profile,
        ];
      case 'admin':
        return [
          places,
          _TabDef(
            'Moderasi',
            Icons.admin_panel_settings_outlined,
            Icons.admin_panel_settings,
            (k) => AdminScreen(key: k, user: user, onPendingChanged: _setPending),
            showDot: () => _pendingPlaces > 0,
          ),
          profile,
        ];
      default:
        return [
          places,
          _TabDef('Favorit', Icons.favorite_border, Icons.favorite,
              (k) => FavoritesScreen(key: k, user: user)),
          profile,
        ];
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.user.role == 'admin') _refreshPending();
  }

  void _setPending(int n) {
    if (mounted && n != _pendingPlaces) setState(() => _pendingPlaces = n);
  }

  Future<void> _refreshPending() async {
    try {
      final items = await AdminService().pendingPlaces();
      _setPending(items.length);
    } catch (_) {
      // Titik merah hanya penanda; kalau gagal dimuat, biarkan nilai lama.
    }
  }

  @override
  void dispose() {
    _placesRefresh.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i == _index) return;
    if (widget.user.role == 'admin') _refreshPending();
    setState(() {
      _index = i;
      _visited.add(i);
      if (i == 0) {
        _placesRefresh.value++; // muat ulang daftar & favorit
      } else {
        _ticks[i] = (_ticks[i] ?? 0) + 1; // bangun ulang tab agar datanya segar
      }
    });
  }

  Widget _page(int i) => _tabs[i].build(ValueKey('tab_${i}_${_ticks[i] ?? 0}'));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < _tabs.length; i++)
            _visited.contains(i) ? _page(i) : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: [
          for (final t in _tabs)
            NavigationDestination(
              icon: Badge(
                smallSize: 10,
                isLabelVisible: t.showDot?.call() ?? false,
                child: Icon(t.icon),
              ),
              selectedIcon: Badge(
                smallSize: 10,
                isLabelVisible: t.showDot?.call() ?? false,
                child: Icon(t.activeIcon),
              ),
              label: t.label,
            ),
        ],
      ),
    );
  }
}
