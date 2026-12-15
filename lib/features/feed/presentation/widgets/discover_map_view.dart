import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme.dart';
import '../../../../core/constants/business_categories.dart';
import '../../../../core/utils/date_formatters.dart';
import '../../../../core/utils/external_launcher.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../../core/widgets/post_badges.dart';
import '../../../business/domain/business.dart';
import '../../../business/presentation/business_providers.dart';
import '../../domain/city_poi.dart';
import '../../domain/feed_post.dart';
import '../feed_providers.dart';
import '../location_providers.dart';

/// Aynı mekândaki (aynı koordinattaki) ilanları tek pin altında gruplar.
class _VenuePinGroup {
  const _VenuePinGroup({
    required this.point,
    required this.posts,
  });

  final GeoPoint point;
  final List<FeedPost> posts;

  PostType get primaryType => posts.first.postType;
}

/// Keşfet ekranının tam etkileşimli Harita Modu:
/// - Etkinlik + Kampanya + Onaylı Mekân/İşletme pinleri
/// - Opsiyonel GPS konumu + yürüme/araç mesafe ve süre hesabı
/// - Çanakkale Belediyesi Açık Veri katmanları (Duraklar, Kent Kart, Wi-Fi, Afet Toplanma)
class DiscoverMapView extends ConsumerStatefulWidget {
  const DiscoverMapView({
    super.key,
    required this.activeTabType,
  });

  final PostType activeTabType;

  @override
  ConsumerState<DiscoverMapView> createState() => _DiscoverMapViewState();
}

class _DiscoverMapViewState extends ConsumerState<DiscoverMapView> {
  final _mapController = MapController();

  bool _showEvents = true;
  bool _showCampaigns = true;
  bool _showBusinesses = true;
  final Set<PoiCategory> _enabledPoiLayers = <PoiCategory>{};

  double _currentZoom = 13.2;
  LatLngBounds? _visibleBounds;
  LatLng _currentCenter = GeoUtils.canakkaleCenter.toLatLng();

  _VenuePinGroup? _selectedGroup;
  int _selectedGroupIndex = 0;
  Business? _selectedBusiness;
  CityPoi? _selectedPoi;
  bool _locating = false;

  void _clearSelection() {
    if (_selectedGroup != null ||
        _selectedBusiness != null ||
        _selectedPoi != null) {
      setState(() {
        _selectedGroup = null;
        _selectedGroupIndex = 0;
        _selectedBusiness = null;
        _selectedPoi = null;
      });
    }
  }

  Future<void> _locateMe({bool moveCamera = true}) async {
    if (_locating) return;
    setState(() => _locating = true);
    final result =
        await ref.read(userLocationProvider.notifier).requestCurrentLocation();
    if (!mounted) return;
    setState(() => _locating = false);

    if (result == LocationRequestResult.granted) {
      final point = ref.read(userLocationProvider);
      if (point != null && moveCamera) {
        _mapController.move(point.toLatLng(), math.max(_currentZoom, 14.5));
      }
      return;
    }

    final msg = switch (result) {
      LocationRequestResult.serviceDisabled =>
        'Konum servisi kapalı. Mesafeleri görmek için cihaz konumunu açabilirsin.',
      LocationRequestResult.permissionDenied =>
        'Konum izni verilmedi. Haritayı Çanakkale Merkez odaklı kullanmaya devam edebilirsin.',
      LocationRequestResult.permissionDeniedForever =>
        'Konum izni kalıcı olarak reddedilmiş. Cihaz ayarlarından Locale için izin verebilirsin.',
      _ => 'Konum şu anda alınamadı, lütfen tekrar dene.',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  List<_VenuePinGroup> _groupPosts(List<FeedPost> posts) {
    final buckets = <String, List<FeedPost>>{};
    final coords = <String, GeoPoint>{};

    for (final p in posts) {
      final pt = p.coordinates;
      if (pt == null) continue;
      final key = '${(pt.lat * 10000).round()}_${(pt.lng * 10000).round()}';
      buckets.putIfAbsent(key, () => <FeedPost>[]).add(p);
      coords.putIfAbsent(key, () => pt);
    }

    return [
      for (final entry in buckets.entries)
        _VenuePinGroup(point: coords[entry.key]!, posts: entry.value),
    ];
  }

  List<CityPoi> _visiblePoisFor(CityPoiBundle? bundle) {
    if (bundle == null || _enabledPoiLayers.isEmpty) return const [];

    final out = <CityPoi>[];
    for (final cat in _enabledPoiLayers) {
      // 351 durak ve 315 otopark uzak zoom'da ekranı boğmasın; yakınlaşınca görünür.
      if (cat.isHighDensity && _currentZoom < 13.8) continue;

      final candidates = bundle.items.where((poi) {
        if (poi.category != cat) return false;
        if (_visibleBounds != null &&
            !_visibleBounds!.contains(poi.point.toLatLng())) {
          return false;
        }
        return true;
      }).toList();

      if (cat.isHighDensity && candidates.length > 90) {
        final centerGeo = GeoPoint(
          _currentCenter.latitude,
          _currentCenter.longitude,
        );
        candidates.sort(
          (a, b) => GeoUtils.distanceMeters(centerGeo, a.point)
              .compareTo(GeoUtils.distanceMeters(centerGeo, b.point)),
        );
        out.addAll(candidates.take(90));
      } else {
        out.addAll(candidates);
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(feedListProvider(PostType.event));
    final campaignsAsync = ref.watch(feedListProvider(PostType.campaign));
    final businessesAsync = ref.watch(approvedBusinessesByCityProvider);
    final userLoc = ref.watch(userLocationProvider);
    final poisBundle = ref.watch(cityPoisProvider).asData?.value;
    final theme = Theme.of(context);

    final postsOnMap = <FeedPost>[
      if (_showEvents) ...(eventsAsync.asData?.value.items ?? const <FeedPost>[]),
      if (_showCampaigns)
        ...(campaignsAsync.asData?.value.items ?? const <FeedPost>[]),
    ];
    final groups = _groupPosts(postsOnMap);
    final businessesOnMap = _showBusinesses
        ? (businessesAsync.asData?.value ?? const <Business>[])
            .where((b) => b.coordinates != null)
            .toList()
        : const <Business>[];
    final visiblePois = _visiblePoisFor(poisBundle);
    final denseZoomHint = _enabledPoiLayers.any((c) => c.isHighDensity) &&
        _currentZoom < 13.8;
    final hasAnySelection =
        _selectedGroup != null ||
        _selectedBusiness != null ||
        _selectedPoi != null;

    final markers = <Marker>[
      // 1. Belediye POI pinleri (alt katman)
      for (final poi in visiblePois)
        Marker(
          point: poi.point.toLatLng(),
          width: 30,
          height: 30,
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedGroup = null;
                _selectedGroupIndex = 0;
                _selectedBusiness = null;
                _selectedPoi = poi;
              });
            },
            child: _PoiMarkerBubble(
              poi: poi,
              selected: _selectedPoi?.id == poi.id,
            ),
          ),
        ),

      // 1.5 Onaylı İşletme & Mekân pinleri
      for (final biz in businessesOnMap)
        Marker(
          point: biz.coordinates!.toLatLng(),
          width: 38,
          height: 38,
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedGroup = null;
                _selectedGroupIndex = 0;
                _selectedPoi = null;
                _selectedBusiness = biz;
              });
            },
            child: _BusinessPinBubble(
              business: biz,
              selected: _selectedBusiness?.id == biz.id,
            ),
          ),
        ),

      // 2. Etkinlik & Kampanya pinleri (ana odak katman)
      for (final group in groups)
        Marker(
          point: group.point.toLatLng(),
          width: 46,
          height: 46,
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedPoi = null;
                _selectedBusiness = null;
                _selectedGroup = group;
                _selectedGroupIndex = 0;
              });
            },
            child: _PostPinBubble(
              group: group,
              selected: _selectedGroup?.point.lat == group.point.lat &&
                  _selectedGroup?.point.lng == group.point.lng,
            ),
          ),
        ),

      // 3. Kullanıcının GPS konumu (mavi nokta)
      if (userLoc != null)
        Marker(
          point: userLoc.toLatLng(),
          width: 24,
          height: 24,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF1D6FE2),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1D6FE2).withValues(alpha: 0.4),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
        ),
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: (userLoc ?? GeoUtils.canakkaleCenter).toLatLng(),
            initialZoom: _currentZoom,
            minZoom: 9.5,
            maxZoom: 18.5,
            onTap: (_, _) => _clearSelection(),
            onPositionChanged: (camera, _) {
              final nextZoom = camera.zoom;
              final nextBounds = camera.visibleBounds;
              final nextCenter = camera.center;
              if ((nextZoom - _currentZoom).abs() > 0.15 ||
                  _visibleBounds == null ||
                  _enabledPoiLayers.isNotEmpty) {
                setState(() {
                  _currentZoom = nextZoom;
                  _visibleBounds = nextBounds;
                  _currentCenter = nextCenter;
                });
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.jenjenrosso.locale',
            ),
            MarkerLayer(markers: markers),
          ],
        ),

        // Üst Katman Seçici (Etkinlikler, Kampanyalar + Belediye Açık Veri Katmanları)
        Positioned(
          top: 10,
          left: 0,
          right: 0,
          child: Column(
            children: [
              SizedBox(
                height: 40,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  scrollDirection: Axis.horizontal,
                  children: [
                    _MapLayerChip(
                      label: 'Etkinlikler',
                      icon: Icons.event_outlined,
                      color: AppTheme.eventAccent,
                      selected: _showEvents,
                      onTap: () => setState(() => _showEvents = !_showEvents),
                    ),
                    const SizedBox(width: 8),
                    _MapLayerChip(
                      label: 'Kampanyalar',
                      icon: Icons.local_offer_outlined,
                      color: AppTheme.campaignAccent,
                      selected: _showCampaigns,
                      onTap: () =>
                          setState(() => _showCampaigns = !_showCampaigns),
                    ),
                    const SizedBox(width: 8),
                    _MapLayerChip(
                      label: 'Mekânlar',
                      icon: Icons.storefront_outlined,
                      color: AppTheme.brandCrimson,
                      selected: _showBusinesses,
                      onTap: () =>
                          setState(() => _showBusinesses = !_showBusinesses),
                    ),
                    if (poisBundle != null) ...[
                      for (final cat in PoiCategory.values.where(
                        (c) => poisBundle.availableCategories.contains(c),
                      )) ...[
                        const SizedBox(width: 8),
                        _MapLayerChip(
                          label: cat.shortLabel,
                          icon: cat.icon,
                          color: cat.color,
                          selected: _enabledPoiLayers.contains(cat),
                          onTap: () {
                            setState(() {
                              if (_enabledPoiLayers.contains(cat)) {
                                _enabledPoiLayers.remove(cat);
                                if (_selectedPoi?.category == cat) {
                                  _selectedPoi = null;
                                }
                              } else {
                                _enabledPoiLayers.add(cat);
                              }
                            });
                          },
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              if (denseZoomHint)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 16, right: 16),
                  child: Material(
                    elevation: 2,
                    color: Colors.white.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        _mapController.move(_currentCenter, 15.0);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.zoom_in_rounded,
                              size: 16,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Durak / otoparkları görmek için yakınlaştır',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Sağ tarafta Konumum + Zoom kontrolleri
        Positioned(
          right: 12,
          bottom: hasAnySelection ? 210 : 78,
          child: Column(
            children: [
              _MapRoundControl(
                tooltip: 'Konumuma Git',
                onTap: _locateMe,
                child: _locating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        userLoc != null
                            ? Icons.my_location_rounded
                            : Icons.location_searching_rounded,
                        size: 20,
                        color: userLoc != null
                            ? const Color(0xFF1D6FE2)
                            : theme.colorScheme.onSurface,
                      ),
              ),
              const SizedBox(height: 8),
              _MapRoundControl(
                tooltip: 'Yakınlaştır',
                onTap: () => _mapController.move(
                  _currentCenter,
                  math.min(18.5, _currentZoom + 1.0),
                ),
                child: const Icon(Icons.add_rounded, size: 20),
              ),
              const SizedBox(height: 6),
              _MapRoundControl(
                tooltip: 'Uzaklaştır',
                onTap: () => _mapController.move(
                  _currentCenter,
                  math.max(9.5, _currentZoom - 1.0),
                ),
                child: const Icon(Icons.remove_rounded, size: 20),
              ),
            ],
          ),
        ),

        // Harita kaynak & Açık Veri atıf etiketi
        Positioned(
          left: 10,
          bottom: hasAnySelection ? 204 : 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _enabledPoiLayers.isNotEmpty
                  ? '© OpenStreetMap • Çanakkale Açık Veri'
                  : '© OpenStreetMap',
              style: const TextStyle(fontSize: 10, color: Color(0xFF475467)),
            ),
          ),
        ),

        // Alt Önizleme Kartı (Seçili İlan Grubu)
        if (_selectedGroup != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: _SelectedPostPreviewCard(
              group: _selectedGroup!,
              currentIndex: _selectedGroupIndex,
              userLocation: userLoc,
              onIndexChanged: (next) =>
                  setState(() => _selectedGroupIndex = next),
              onClose: _clearSelection,
              onRequestLocation: () => _locateMe(moveCamera: false),
            ),
          ),

        // Alt Önizleme Kartı (Seçili İşletme / Mekân)
        if (_selectedBusiness != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: _SelectedBusinessPreviewCard(
              business: _selectedBusiness!,
              userLocation: userLoc,
              onClose: _clearSelection,
            ),
          ),

        // Alt Önizleme Kartı (Seçili Belediye POI Noktası)
        if (_selectedPoi != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: _SelectedPoiPreviewCard(
              poi: _selectedPoi!,
              sourceName: poisBundle?.sourceName ??
                  'Çanakkale Belediyesi Açık Veri Portalı',
              userLocation: userLoc,
              onClose: _clearSelection,
              onRequestLocation: () => _locateMe(moveCamera: false),
            ),
          ),
      ],
    );
  }
}

class _MapLayerChip extends StatelessWidget {
  const _MapLayerChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 2,
      color: selected ? color : Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? color : const Color(0xFFD0D5DD),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? Colors.white : color,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : const Color(0xFF1D2939),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PostPinBubble extends StatelessWidget {
  const _PostPinBubble({
    required this.group,
    required this.selected,
  });

  final _VenuePinGroup group;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentForPostType(group.primaryType);
    final count = group.posts.length;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: selected ? 40 : 34,
          height: selected ? 40 : 34,
          decoration: BoxDecoration(
            color: accent,
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white,
              width: selected ? 3 : 2.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: selected ? 0.34 : 0.22),
                blurRadius: selected ? 10 : 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            group.primaryType.icon,
            size: selected ? 20 : 17,
            color: Colors.white,
          ),
        ),
        if (count > 1)
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: AppTheme.businessSlateDark,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(
                '$count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PoiMarkerBubble extends StatelessWidget {
  const _PoiMarkerBubble({
    required this.poi,
    required this.selected,
  });

  final CityPoi poi;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: selected ? 30 : 25,
      height: selected ? 30 : 25,
      decoration: BoxDecoration(
        color: selected ? poi.category.color : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: poi.category.color,
          width: selected ? 2.5 : 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Icon(
        poi.category.icon,
        size: selected ? 16 : 13,
        color: selected ? Colors.white : poi.category.color,
      ),
    );
  }
}

class _MapRoundControl extends StatelessWidget {
  const _MapRoundControl({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        elevation: 3,
        color: Colors.white,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 42, height: 42, child: Center(child: child)),
        ),
      ),
    );
  }
}

class _SelectedPostPreviewCard extends StatelessWidget {
  const _SelectedPostPreviewCard({
    required this.group,
    required this.currentIndex,
    required this.userLocation,
    required this.onIndexChanged,
    required this.onClose,
    required this.onRequestLocation,
  });

  final _VenuePinGroup group;
  final int currentIndex;
  final GeoPoint? userLocation;
  final ValueChanged<int> onIndexChanged;
  final VoidCallback onClose;
  final VoidCallback onRequestLocation;

  @override
  Widget build(BuildContext context) {
    final safeIdx = currentIndex.clamp(0, group.posts.length - 1);
    final post = group.posts[safeIdx];
    final theme = Theme.of(context);
    final accent = AppTheme.accentForPostType(post.postType);
    final travel = userLocation != null
        ? GeoUtils.estimateTravel(userLocation!, group.point)
        : null;
    final mapsUrl = post.effectiveMapsUrl ??
        'https://www.google.com/maps/search/?api=1&query=${group.point.lat},${group.point.lng}';

    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(20),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusPill(
                  label: post.postType.singularLabel,
                  icon: post.postType.icon,
                  backgroundColor: accent.withValues(alpha: 0.13),
                  foregroundColor: accent,
                ),
                const SizedBox(width: 6),
                if (post.postType == PostType.event &&
                    post.eventStartAt != null)
                  StatusPill(
                    label: DateFormatters.formatEventShort(post.eventStartAt!),
                    backgroundColor: theme.colorScheme.surfaceContainerHigh,
                    foregroundColor: theme.colorScheme.onSurfaceVariant,
                  ),
                const Spacer(),
                if (group.posts.length > 1) ...[
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: safeIdx > 0
                        ? () => onIndexChanged(safeIdx - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left_rounded, size: 20),
                  ),
                  Text(
                    '${safeIdx + 1}/${group.posts.length}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: safeIdx < group.posts.length - 1
                        ? () => onIndexChanged(safeIdx + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded, size: 20),
                  ),
                ],
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              post.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${post.eventLocationName ?? post.businessName} • ${post.district}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            if (travel != null)
              _TravelInfoRow(travel: travel)
            else
              InkWell(
                onTap: onRequestLocation,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.near_me_outlined,
                        size: 15,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Yürüme & araç mesafesini görmek için konum aç',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => context.push('/post/${post.id}'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 42),
                    ),
                    child: const Text('İlanı Aç'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => ExternalLauncher.openMapsUrl(mapsUrl),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                    ),
                    icon: const Icon(Icons.directions_outlined, size: 18),
                    label: const Text('Yol Tarifi'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedPoiPreviewCard extends StatelessWidget {
  const _SelectedPoiPreviewCard({
    required this.poi,
    required this.sourceName,
    required this.userLocation,
    required this.onClose,
    required this.onRequestLocation,
  });

  final CityPoi poi;
  final String sourceName;
  final GeoPoint? userLocation;
  final VoidCallback onClose;
  final VoidCallback onRequestLocation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final travel = userLocation != null
        ? GeoUtils.estimateTravel(userLocation!, poi.point)
        : null;

    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(20),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusPill(
                  label: poi.category.label,
                  icon: poi.category.icon,
                  backgroundColor: poi.category.color.withValues(alpha: 0.13),
                  foregroundColor: poi.category.color,
                ),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              poi.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (poi.subtitle.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                poi.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            if (travel != null)
              _TravelInfoRow(travel: travel)
            else
              InkWell(
                onTap: onRequestLocation,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.near_me_outlined,
                      size: 15,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Mesafeyi görmek için konum aç',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Kaynak: $sourceName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () =>
                      ExternalLauncher.openMapsUrl(poi.googleMapsUrl),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.directions_outlined, size: 17),
                  label: const Text('Yol Tarifi'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TravelInfoRow extends StatelessWidget {
  const _TravelInfoRow({required this.travel});

  final TravelEstimate travel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 10,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StatusPill(
          label: travel.distanceLabel,
          icon: Icons.near_me_outlined,
          backgroundColor: const Color(0xFFE8F1FB),
          foregroundColor: const Color(0xFF1D5D9B),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.directions_walk_rounded,
              size: 16,
              color: theme.colorScheme.onSurface,
            ),
            const SizedBox(width: 3),
            Text(
              '~${travel.walkingLabel}',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.directions_car_outlined,
              size: 16,
              color: theme.colorScheme.onSurface,
            ),
            const SizedBox(width: 3),
            Text(
              '~${travel.drivingLabel}',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BusinessPinBubble extends StatelessWidget {
  const _BusinessPinBubble({
    required this.business,
    required this.selected,
  });

  final Business business;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: selected ? 1.15 : 1.0,
      duration: const Duration(milliseconds: 140),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.brandCrimson,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Colors.white : const Color(0xFFFFE4E6),
            width: selected ? 3 : 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          business.categoryEnum.icon,
          size: 18,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _SelectedBusinessPreviewCard extends StatelessWidget {
  const _SelectedBusinessPreviewCard({
    required this.business,
    required this.userLocation,
    required this.onClose,
  });

  final Business business;
  final GeoPoint? userLocation;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final coords = business.coordinates;
    final travel = (userLocation != null && coords != null)
        ? GeoUtils.estimateTravel(userLocation!, coords)
        : null;
    final mapsTarget = (business.mapsUrl != null &&
            business.mapsUrl!.trim().isNotEmpty)
        ? business.mapsUrl!.trim()
        : (coords != null
            ? 'https://maps.google.com/?q=${coords.lat},${coords.lng}'
            : null);

    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: AppTheme.brandCrimson.withValues(alpha: 0.3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                BusinessAvatar(
                  name: business.name,
                  logoUrl: business.logoUrl,
                  radius: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        business.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${business.categoryEnum.label} • ${business.district}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, size: 20),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (business.address != null &&
                business.address!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                business.address!.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (travel != null) ...[
              const SizedBox(height: 8),
              _TravelInfoRow(travel: travel),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => context.push('/business/${business.id}'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 42),
                    ),
                    icon: const Icon(Icons.storefront_outlined, size: 18),
                    label: const Text('Profili Gör'),
                  ),
                ),
                if (mapsTarget != null) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => ExternalLauncher.openMapsUrl(mapsTarget),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                    ),
                    icon: const Icon(Icons.directions_outlined, size: 18),
                    label: const Text('Yol Tarifi'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

