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

// Asumsi skala skor 0-10. Ubah batas di sini kalau skalanya berbeda.
Color _scoreColor(double score) {
  if (score >= 7) return const Color(0xFF107C10); // hijau
  if (score >= 4) return const Color(0xFFC19C00); // kuning
  return const Color(0xFFD83B01); // oranye
}

class ScoreBadge extends StatelessWidget {
  final Place place;
  const ScoreBadge({super.key, required this.place});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final score = place.score;
    final hasScore = score != null;
    final color = hasScore ? _scoreColor(score.toDouble()) : scheme.outline;

    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: hasScore
          ? Text(
              place.scoreLabel,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: color,
              ),
            )
          : Icon(Icons.hourglass_empty_rounded, size: 22, color: color),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;
  const _Tag(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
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

  /// Pemuatan bertahap (opsional). Tanpa ini, daftar tampil apa adanya.
  final VoidCallback? onLoadMore;
  final bool hasMore;
  final bool loadingMore;
  final ScrollController? controller;

  const PlaceListView({
    super.key,
    required this.places,
    required this.onTap,
    required this.onRefresh,
    this.favoriteIds,
    this.onToggleFavorite,
    this.onLoadMore,
    this.hasMore = false,
    this.loadingMore = false,
    this.controller,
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
          : NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (hasMore &&
                    !loadingMore &&
                    onLoadMore != null &&
                    n.metrics.extentAfter < 400) {
                  onLoadMore!();
                }
                return false;
              },
              child: ListView.builder(
                controller: controller,
                physics: const AlwaysScrollableScrollPhysics(),
                // Ruang bawah supaya tombol "Tambah tempat" tidak menutupi kartu terakhir.
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: places.length + (hasMore ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i >= places.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    );
                  }
                  return _PlaceCard(
                    place: places[i],
                    onTap: onTap,
                    favoriteIds: favoriteIds,
                    onToggleFavorite: onToggleFavorite,
                  );
                },
              ),
            ),
    );
  }
}

class _PlaceCard extends StatelessWidget {
  final Place place;
  final void Function(Place) onTap;
  final Set<int>? favoriteIds;
  final void Function(Place)? onToggleFavorite;

  const _PlaceCard({
    required this.place,
    required this.onTap,
    this.favoriteIds,
    this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isFav = favoriteIds?.contains(place.id) == true;
    final verified = place.status == 'verified';

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onTap(place),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScoreBadge(place: place),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      place.address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (place.score == null)
                          _Tag('Belum ada skor', scheme.outline),
                        if (!verified)
                          _Tag(place.statusLabel, const Color(0xFFD83B01)),
                      ],
                    ),
                  ],
                ),
              ),
              if (onToggleFavorite != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip:
                      isFav ? 'Hapus dari favorit' : 'Tambah ke favorit',
                  icon: Icon(
                    isFav ? Icons.favorite : Icons.favorite_border,
                    color: isFav ? Colors.red : null,
                  ),
                  onPressed: () => onToggleFavorite!(place),
                ),
            ],
          ),
        ),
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
