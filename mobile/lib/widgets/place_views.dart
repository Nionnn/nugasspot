import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/place.dart';

const osmTiles = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const osmUserAgent = 'id.nugasspot.mobile';

class OsmAttribution extends StatelessWidget {
  const OsmAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      color: Colors.white70,
      child: const Text(
        '© OpenStreetMap contributors',
        style: TextStyle(fontSize: 10, color: Colors.black87),
      ),
    );
  }
}

class ScoreBadge extends StatelessWidget {
  final Place place;
  const ScoreBadge({super.key, required this.place});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: 22,
      backgroundColor: place.score == null
          ? scheme.surfaceContainerHighest
          : scheme.primaryContainer,
      child: Text(
        place.scoreLabel,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class PlaceListView extends StatelessWidget {
  final List<Place> places;
  final void Function(Place) onTap;
  final Future<void> Function() onRefresh;
  final Set<int>? favoriteIds; // null = tanpa ikon hati
  final void Function(Place)? onToggleFavorite;

  const PlaceListView({
    super.key,
    required this.places,
    required this.onTap,
    required this.onRefresh,
    this.favoriteIds,
    this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: places.isEmpty
          ? ListView(
              children: const [
                Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Belum ada tempat yang cocok. Ubah kata kunci atau filter, lalu coba lagi.',
                  ),
                ),
              ],
            )
          : ListView.separated(
              itemCount: places.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final p = places[i];
                return ListTile(
                  leading: ScoreBadge(place: p),
                  title: Text(p.name),
                  subtitle: Text(
                    p.status == 'verified'
                        ? p.address
                        : '${p.address}\n${p.statusLabel}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: p.status != 'verified',
                  trailing: onToggleFavorite == null
                      ? const Icon(Icons.chevron_right)
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: favoriteIds?.contains(p.id) == true
                                  ? 'Hapus dari favorit'
                                  : 'Tambah ke favorit',
                              icon: Icon(
                                favoriteIds?.contains(p.id) == true
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                color: favoriteIds?.contains(p.id) == true ? Colors.red : null,
                              ),
                              onPressed: () => onToggleFavorite!(p),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                  onTap: () => onTap(p),
                );
              },
            ),
    );
  }
}

class PlaceMapView extends StatelessWidget {
  final List<Place> places;
  final void Function(Place) onTap;

  const PlaceMapView({super.key, required this.places, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final center = places.isEmpty
        ? const LatLng(-7.2575, 112.7521) // Surabaya
        : LatLng(
            places.map((p) => p.latitude).reduce((a, b) => a + b) /
                places.length,
            places.map((p) => p.longitude).reduce((a, b) => a + b) /
                places.length,
          );

    return Stack(
      children: [
        FlutterMap(
          key: ValueKey(places.map((p) => p.id).join(',')),
          options: MapOptions(initialCenter: center, initialZoom: 12),
          children: [
            TileLayer(
              urlTemplate: osmTiles,
              userAgentPackageName: osmUserAgent,
            ),
            MarkerLayer(
              markers: [
                for (final p in places)
                  Marker(
                    point: LatLng(p.latitude, p.longitude),
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      onTap: () => onTap(p),
                      child: Icon(
                        Icons.location_on,
                        size: 40,
                        color: p.status == 'verified'
                            ? scheme.primary
                            : Colors.orange,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        const Positioned(right: 4, bottom: 4, child: OsmAttribution()),
      ],
    );
  }
}
