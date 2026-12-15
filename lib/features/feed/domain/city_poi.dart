import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/geo_utils.dart';

/// Şehir haritasında açılıp kapanabilen pratik nokta (POI) katmanları.
enum PoiCategory {
  dutyPharmacy(
    'duty_pharmacy',
    'Nöbetçi Eczaneler',
    'Nöbetçi Eczane',
    Icons.local_pharmacy_outlined,
    Color(0xFFC62828),
  ),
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
  smartKiosk(
    'smart_kiosk',
    'Akıllı Vezne (Su Yükleme)',
    'Su / Vezne',
    Icons.water_drop_outlined,
    Color(0xFF0284C7),
  ),
  atm(
    'atm',
    'ATM & Bankalar',
    'ATM',
    Icons.atm_rounded,
    Color(0xFF15803D),
  ),
  parking(
    'parking',
    'Otoparklar',
    'Otopark',
    Icons.local_parking_rounded,
    Color(0xFF475467),
  ),
  evCharging(
    'ev_charging',
    'EV Şarj İstasyonları',
    'EV Şarj',
    Icons.ev_station_outlined,
    Color(0xFF0D9488),
  ),
  taxi(
    'taxi',
    'Taksi Durakları',
    'Taksi',
    Icons.local_taxi_outlined,
    Color(0xFFCA8A04),
  ),
  ferry(
    'ferry',
    'Feribot & İskeleler',
    'Feribot',
    Icons.directions_boat_outlined,
    Color(0xFF0369A1),
  ),
  health(
    'health',
    'Hastane & Sağlık',
    'Sağlık',
    Icons.local_hospital_outlined,
    Color(0xFFDC2626),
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

  bool get isHighDensity =>
      this == PoiCategory.busStop || this == PoiCategory.parking;

  static PoiCategory? fromValue(String? raw) {
    for (final c in PoiCategory.values) {
      if (c.value == raw) return c;
    }
    return null;
  }
}

/// Haritada gösterilen tek bir şehir noktası (Belediye, OSM veya Nöbetçi Eczane).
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
      id: (json['external_id'] as String?) ??
          (json['id'] as String?) ??
          name,
      category: category,
      name: name,
      subtitle: (json['subtitle'] as String?)?.trim() ?? '',
      point: GeoPoint(lat, lng),
    );
  }
}

/// Bir şehre ait şehir noktaları paketi + kaynak/lisans bilgisi.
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

  Set<PoiCategory> get availableCategories =>
      items.map((e) => e.category).toSet();

  /// Verilen koordinata en yakın POI'yi (varsa maxStraightMeters sınırı içinde) bulur.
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

  /// Önce Supabase `city_pois` tablosundaki canlı veriyi (günlük nöbetçi eczane
  /// dahil) okur; tablo boşsa veya çevrimdışıysa yerel asset paketiyle birleştirir.
  static Future<CityPoiBundle?> loadLiveOrAsset({
    required SupabaseClient client,
    required String cityId,
  }) async {
    final assetBundle = await loadForCity(cityId);
    final liveItems = <CityPoi>[];

    try {
      final rows = await client
          .from('city_pois')
          .select('external_id, category, name, subtitle, lat, lng')
          .eq('city_id', cityId)
          .limit(2000);
      for (final row in rows as List<dynamic>) {
        if (row is Map) {
          final poi = CityPoi.fromJson(Map<String, dynamic>.from(row));
          if (poi != null) liveItems.add(poi);
        }
      }
    } catch (_) {
      // Tablo henüz uygulanmadıysa veya ağ yoksa sessizce yerel pakete düşülür.
    }

    if (liveItems.isEmpty) return assetBundle;
    if (assetBundle == null) {
      return CityPoiBundle(
        cityId: cityId,
        sourceName: 'Çanakkale Belediyesi Açık Veri & OpenStreetMap',
        sourceLicense: 'Çanakkale Açık Veri Lisansı & ODbL',
        items: liveItems,
      );
    }

    // Canlıda bulunan kategoriler yerel paketin üzerine yazar; diğerleri yerel paketten gelir.
    final liveCats = liveItems.map((e) => e.category).toSet();
    final merged = <CityPoi>[
      ...liveItems,
      ...assetBundle.items.where((e) => !liveCats.contains(e.category)),
    ];
    return CityPoiBundle(
      cityId: cityId,
      sourceName: assetBundle.sourceName,
      sourceLicense: assetBundle.sourceLicense,
      items: merged,
    );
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
            'Çanakkale Belediyesi Açık Veri & OpenStreetMap',
        sourceLicense: (decoded['source_license'] as String?) ??
            'Çanakkale Açık Veri Lisansı & ODbL',
        items: parsed,
      );
    } catch (_) {
      return null;
    }
  }
}
