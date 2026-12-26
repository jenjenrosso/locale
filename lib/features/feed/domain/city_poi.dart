import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/geo_utils.dart';

/// Şehir haritasında açılıp kapanabilen pratik nokta (POI) katmanları (81 İl uyumlu).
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
  // Opsiyonel belediye açık veri katmanları (verisi olan şehirlerde otomatik çıkar)
  kentKart(
    'kent_kart',
    'Ulaşım Kartı Bayileri',
    'Ulaşım Kartı',
    Icons.credit_card_outlined,
    Color(0xFF0E7C66),
  ),
  smartKiosk(
    'smart_kiosk',
    'Akıllı Vezne',
    'Belediye Vezne',
    Icons.water_drop_outlined,
    Color(0xFF0284C7),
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

/// Haritada gösterilen tek bir şehir noktası (Nöbetçi Eczane, OSM veya Belediye).
class CityPoi {
  const CityPoi({
    required this.id,
    required this.category,
    required this.name,
    required this.point,
    this.subtitle = '',
    this.sourceName = '',
  });

  final String id;
  final PoiCategory category;
  final String name;
  final GeoPoint point;
  final String subtitle;
  final String sourceName;

  String get googleMapsUrl =>
      'https://www.google.com/maps/search/?api=1&query=${point.lat},${point.lng}';

  static CityPoi? fromJson(Map<String, dynamic> json) {
    final category = PoiCategory.fromValue(json['category'] as String?);
    final name = (json['name'] as String?)?.trim() ?? '';
    final lat = (json['lat'] as num?)?.toDouble();
    final lng = (json['lng'] as num?)?.toDouble();
    if (category == null || name.isEmpty || lat == null || lng == null) {
      return null;
    }
    return CityPoi(
      id: (json['id'] as String?) ??
          (json['external_id'] as String?) ??
          '${category.value}_${lat}_$lng',
      category: category,
      name: name,
      point: GeoPoint(lat, lng),
      subtitle: (json['subtitle'] as String?)?.trim() ?? '',
      sourceName: (json['source_name'] as String?)?.trim() ?? '',
    );
  }
}

/// Seçili şehir için yüklenen POI paketi (Canlı Supabase + Statik CDN + Yerel Önbellek).
class CityPoiBundle {
  const CityPoiBundle({
    required this.cityId,
    required this.sourceName,
    required this.sourceLicense,
    required this.items,
  });

  static const String _cdnBaseUrl = 'https://jenjenrosso.github.io/locale/pois';
  static const String _cachePrefix = 'poi_cdn_cache_v1_';
  static const String _cacheTsPrefix = 'poi_cdn_ts_v1_';
  static const Duration _cacheTtl = Duration(days: 7);

  final String cityId;
  final String sourceName;
  final String sourceLicense;
  final List<CityPoi> items;

  Set<PoiCategory> get availableCategories =>
      items.map((e) => e.category).toSet();

  /// Belirli bir kategoride verilen konuma en yakın POI noktasını bulur.
  ({CityPoi poi, TravelEstimate estimate})? findNearest({
    required GeoPoint origin,
    required PoiCategory category,
    double maxStraightMeters = 2000,
  }) {
    CityPoi? best;
    var bestDist = double.infinity;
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

  /// 81 il uyumlu çok katmanlı yükleyici:
  /// 1) Supabase `city_pois` (günlük nöbetçi eczaneler + varsa şehir belediye verileri)
  /// 2) Şehir bazlı statik OSM JSON CDN (`/pois/{cityId}.json`, 7 gün yerel önbellekli)
  /// 3) Çevrimdışı / ilk kurulum yedeği (varsa yerel asset)
  static Future<CityPoiBundle?> loadLiveOrAsset({
    required SupabaseClient client,
    required String cityId,
    SharedPreferences? prefs,
  }) async {
    final results = await Future.wait<dynamic>([
      _fetchLiveSupabasePois(client, cityId),
      _loadCdnPack(cityId, prefs: prefs),
      loadForCity(cityId),
    ]);

    final liveItems = results[0] as List<CityPoi>;
    final cdnBundle = results[1] as CityPoiBundle?;
    final assetBundle = results[2] as CityPoiBundle?;

    final staticBundle = cdnBundle ?? assetBundle;
    if (liveItems.isEmpty && staticBundle == null) return null;
    if (liveItems.isEmpty) return staticBundle;
    if (staticBundle == null) {
      final hasDuty = liveItems.any((e) => e.category == PoiCategory.dutyPharmacy);
      return CityPoiBundle(
        cityId: cityId,
        sourceName: hasDuty
            ? 'Veri: Eczane Adresi • OpenStreetMap'
            : 'OpenStreetMap Katkıcıları',
        sourceLicense: 'CC BY 4.0 & ODbL',
        items: liveItems,
      );
    }

    // Canlı Supabase kategorileri (örn. günlük duty_pharmacy) statik paketin üzerine yazar.
    final liveCats = liveItems.map((e) => e.category).toSet();
    final merged = <CityPoi>[
      ...liveItems,
      ...staticBundle.items.where((e) => !liveCats.contains(e.category)),
    ];
    final hasDuty = merged.any((e) => e.category == PoiCategory.dutyPharmacy);
    final attribution = hasDuty && !staticBundle.sourceName.contains('Eczane Adresi')
        ? '${staticBundle.sourceName} • Veri: Eczane Adresi'
        : staticBundle.sourceName;

    return CityPoiBundle(
      cityId: cityId,
      sourceName: attribution,
      sourceLicense: staticBundle.sourceLicense,
      items: merged,
    );
  }

  static Future<List<CityPoi>> _fetchLiveSupabasePois(
    SupabaseClient client,
    String cityId,
  ) async {
    try {
      final rows = await client
          .from('city_pois')
          .select('external_id, category, name, subtitle, lat, lng, source_name')
          .eq('city_id', cityId)
          .limit(2000);
      final out = <CityPoi>[];
      for (final row in rows as List<dynamic>) {
        if (row is Map) {
          final poi = CityPoi.fromJson(Map<String, dynamic>.from(row));
          if (poi != null) out.add(poi);
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  static Future<CityPoiBundle?> _loadCdnPack(
    String cityId, {
    SharedPreferences? prefs,
  }) async {
    final cacheKey = '$_cachePrefix$cityId';
    final tsKey = '$_cacheTsPrefix$cityId';

    // 1. Taze cihaz önbelleği varsa anında dön
    if (prefs != null) {
      final cachedRaw = prefs.getString(cacheKey);
      final cachedTs = prefs.getInt(tsKey) ?? 0;
      final age = DateTime.now().millisecondsSinceEpoch - cachedTs;
      if (cachedRaw != null &&
          cachedRaw.isNotEmpty &&
          age < _cacheTtl.inMilliseconds) {
        final parsed = _parseBundleJson(cachedRaw, cityId);
        if (parsed != null) return parsed;
      }
    }

    // 2. Statik CDN'den (/pois/{cityId}.json) indir ve önbellekle
    try {
      final uri = Uri.parse('$_cdnBaseUrl/$cityId.json');
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200 && resp.body.trim().startsWith('{')) {
        final parsed = _parseBundleJson(resp.body, cityId);
        if (parsed != null) {
          if (prefs != null && resp.body.length < 1500000) {
            await prefs.setString(cacheKey, resp.body);
            await prefs.setInt(tsKey, DateTime.now().millisecondsSinceEpoch);
          }
          return parsed;
        }
      }
    } catch (_) {
      // Ağ hatasında varsa eski önbelleği kullan
      final stale = prefs?.getString(cacheKey);
      if (stale != null && stale.isNotEmpty) {
        return _parseBundleJson(stale, cityId);
      }
    }
    return null;
  }

  static CityPoiBundle? _parseBundleJson(String raw, String fallbackCityId) {
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final rawItems = (decoded['items'] as List<dynamic>? ?? const []);
      final parsed = <CityPoi>[];
      for (final row in rawItems) {
        if (row is Map) {
          final poi = CityPoi.fromJson(Map<String, dynamic>.from(row));
          if (poi != null) parsed.add(poi);
        }
      }
      if (parsed.isEmpty) return null;
      return CityPoiBundle(
        cityId: (decoded['city_id'] as String?) ?? fallbackCityId,
        sourceName: (decoded['source_name'] as String?) ??
            'OpenStreetMap Katkıcıları',
        sourceLicense: (decoded['source_license'] as String?) ?? 'ODbL',
        items: parsed,
      );
    } catch (_) {
      return null;
    }
  }

  /// Yerel paket yedeği (yalnızca asset mevcutsa kullanılır).
  static Future<CityPoiBundle?> loadForCity(String cityId) async {
    if (cityId != 'canakkale') return null;
    try {
      final raw = await rootBundle.loadString('assets/data/canakkale_pois.json');
      return _parseBundleJson(raw, cityId);
    } catch (_) {
      return null;
    }
  }
}
