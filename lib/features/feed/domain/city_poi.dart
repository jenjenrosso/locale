import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/geo_utils.dart';

/// Belediye Açık Veri şehir noktaları (POI) katmanları.
enum PoiCategory {
  busStop(
    'bus_stop',
    'Otobüs Durakları',
    'Duraklar',
    Icons.directions_bus_outlined,
    Color(0xFF1E5AA8),
  ),
  kentKart(
    'kent_kart',
    'Kent Kart Bayileri',
    'Kent Kart',
    Icons.credit_card_outlined,
    Color(0xFF0E7C66),
  ),
  wifi(
    'wifi',
    'Belediye Wi-Fi',
    'Wi-Fi',
    Icons.wifi_rounded,
    Color(0xFF7C3AED),
  ),
  assembly(
    'assembly',
    'Afet Toplanma Alanları',
    'Toplanma',
    Icons.shield_outlined,
    Color(0xFFD97706),
  );

  const PoiCategory(
    this.value,
    this.label,
    this.shortLabel,
    this.icon,
    this.color,
  );

  final String value;
  final String label;
  final String shortLabel;
  final IconData icon;
  final Color color;

  static PoiCategory? fromValue(String? raw) {
    for (final c in PoiCategory.values) {
      if (c.value == raw) return c;
    }
    return null;
  }
}

/// Haritada gösterilen tek bir belediye açık veri noktası.
class CityPoi {
  const CityPoi({
    required this.id,
    required this.category,
    required this.name,
    required this.subtitle,
    required this.point,
  });

  final String id;
  final PoiCategory category;
  final String name;
  final String subtitle;
  final GeoPoint point;

  String get googleMapsUrl =>
      'https://www.google.com/maps/search/?api=1&query=${point.lat},${point.lng}';

  static CityPoi? fromJson(Map<String, dynamic> json) {
    final category = PoiCategory.fromValue(json['category'] as String?);
    final lat = (json['lat'] as num?)?.toDouble();
    final lng = (json['lng'] as num?)?.toDouble();
    final name = (json['name'] as String?)?.trim() ?? '';
    if (category == null || lat == null || lng == null || name.isEmpty) {
      return null;
    }
    return CityPoi(
      id: (json['id'] as String?) ?? name,
      category: category,
      name: name,
      subtitle: (json['subtitle'] as String?)?.trim() ?? '',
      point: GeoPoint(lat, lng),
    );
  }
}

/// Bir şehre ait belediye açık veri paketi + lisans bilgisi.
class CityPoiBundle {
  const CityPoiBundle({
    required this.cityId,
    required this.sourceName,
    required this.sourceLicense,
    required this.items,
  });

  final String cityId;
  final String sourceName;
  final String sourceLicense;
  final List<CityPoi> items;

  List<CityPoi> byCategory(PoiCategory category) =>
      items.where((p) => p.category == category).toList();

  /// Verilen koordinata en yakın POI'yi (varsa maxMeters sınırı içinde) bulur.
  ({CityPoi poi, TravelEstimate estimate})? findNearest({
    required GeoPoint origin,
    required PoiCategory category,
    double maxStraightMeters = 2500,
  }) {
    CityPoi? best;
    double bestDist = double.infinity;

    for (final poi in items) {
      if (poi.category != category) continue;
      final d = GeoUtils.distanceMeters(origin, poi.point);
      if (d < bestDist && d <= maxStraightMeters) {
        bestDist = d;
        best = poi;
      }
    }
    if (best == null) return null;
    return (poi: best, estimate: GeoUtils.estimateTravel(origin, best.point));
  }

  static Future<CityPoiBundle?> loadForCity(String cityId) async {
    if (cityId != 'canakkale') return null;
    try {
      final raw = await rootBundle.loadString('assets/data/canakkale_pois.json');
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final rawItems = (decoded['items'] as List<dynamic>? ?? const []);
      final parsed = <CityPoi>[];
      for (final row in rawItems) {
        if (row is Map) {
          final poi = CityPoi.fromJson(Map<String, dynamic>.from(row));
          if (poi != null) parsed.add(poi);
        }
      }
      return CityPoiBundle(
        cityId: (decoded['city_id'] as String?) ?? cityId,
        sourceName: (decoded['source_name'] as String?) ??
            'Çanakkale Belediyesi Açık Veri Portalı',
        sourceLicense: (decoded['source_license'] as String?) ??
            'Çanakkale Açık Veri Lisansı',
        items: parsed,
      );
    } catch (_) {
      return null;
    }
  }
}
