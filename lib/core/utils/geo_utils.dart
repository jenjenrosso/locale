import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Enlem / boylam çifti (harita, mesafe ve yürüyüş/araç süre hesabı için).
class GeoPoint {
  const GeoPoint(this.lat, this.lng);

  final double lat;
  final double lng;

  LatLng toLatLng() => LatLng(lat, lng);
}

/// Mesafe ve tahmini ulaşım süresi özeti.
class TravelEstimate {
  const TravelEstimate({
    required this.straightMeters,
    required this.roadMeters,
    required this.walkingMinutes,
    required this.drivingMinutes,
  });

  final double straightMeters;
  final double roadMeters;
  final int walkingMinutes;
  final int drivingMinutes;

  String get distanceLabel => GeoUtils.formatDistance(roadMeters);

  String get walkingLabel => GeoUtils.formatMinutes(walkingMinutes);

  String get drivingLabel => GeoUtils.formatMinutes(drivingMinutes);

  String get compactSummary => distanceLabel;
}

/// Türkiye harita, koordinat ayıklama ve Haversine mesafe/süre yardımcıları.
abstract final class GeoUtils {
  static const GeoPoint turkiyeCenter = GeoPoint(39.0, 35.2);
  static const GeoPoint canakkaleCenter = GeoPoint(40.1553, 26.4142);

  /// Türkçe karakter duyarsız arama normalizasyonu (`Çanakkale` -> `canakkale`).
  static String normalizeTr(String raw) {
    return raw
        .replaceAll('İ', 'i')
        .replaceAll('I', 'i')
        .replaceAll('ı', 'i')
        .replaceAll('Ç', 'c')
        .replaceAll('ç', 'c')
        .replaceAll('Ğ', 'g')
        .replaceAll('ğ', 'g')
        .replaceAll('Ö', 'o')
        .replaceAll('ö', 'o')
        .replaceAll('Ş', 's')
        .replaceAll('ş', 's')
        .replaceAll('Ü', 'u')
        .replaceAll('ü', 'u')
        .toLowerCase()
        .trim();
  }

  static const double _earthRadiusMeters = 6371000.0;

  /// Şehir içi gerçekçi yol katsayısı (kuş uçuşuna göre sokak dönüş payı).
  static const double _cityRoadFactor = 1.25;

  static final RegExp _coordPairRe = RegExp(
    r'(-?\d{1,2}\.\d{3,})\s*,\s*(-?\d{1,3}\.\d{3,})',
  );

  /// Bilinen Çanakkale kültür/etkinlik mekanlarının doğrulanmış koordinatları.
  static const Map<String, GeoPoint> _knownCanakkaleVenues = {
    'turhan mildon': GeoPoint(40.1066, 26.4052),
    'mildon': GeoPoint(40.1066, 26.4052),
    'kent müzesi': GeoPoint(40.1486, 26.4024),
    'kent muzesi': GeoPoint(40.1486, 26.4024),
    'seramik müzesi': GeoPoint(40.1490, 26.4018),
    'seramik muzesi': GeoPoint(40.1490, 26.4018),
    'yazar ve sanatçı evi': GeoPoint(40.1483, 26.4019),
    'yazar ve sanatci evi': GeoPoint(40.1483, 26.4019),
    'troya sergi': GeoPoint(40.1516, 26.4084),
    'troya kültür': GeoPoint(40.1516, 26.4084),
    'belediye kültür merkezi': GeoPoint(40.1515, 26.4086),
    'kültür merkezi salonu': GeoPoint(40.1515, 26.4086),
    'çanakkale belediyesi kültür': GeoPoint(40.1515, 26.4086),
    'içdaş': GeoPoint(40.1126, 26.4222),
    'icdas': GeoPoint(40.1126, 26.4222),
    'terzioğlu': GeoPoint(40.1117, 26.4210),
    'terzioglu': GeoPoint(40.1117, 26.4210),
    'çomü': GeoPoint(40.1117, 26.4210),
    'anafartalar': GeoPoint(40.1525, 26.4105),
    'kordon': GeoPoint(40.1544, 26.4038),
    'yeni kordon': GeoPoint(40.1302, 26.4015),
    'halk bahçesi': GeoPoint(40.1522, 26.4071),
    'halk bahcesi': GeoPoint(40.1522, 26.4071),
    'çağlar kaynak': GeoPoint(40.1456, 26.4033),
    'the keep': GeoPoint(40.1519, 26.4041),
    'container hall': GeoPoint(40.1511, 26.4064),
    'hayal kahvesi': GeoPoint(40.1528, 26.4036),
    'troya müzesi': GeoPoint(39.9576, 26.2454),
    'troya muzesi': GeoPoint(39.9576, 26.2454),
    '17 burda': GeoPoint(40.1292, 26.4184),
    'mrg': GeoPoint(40.2286, 27.2422),
  };

  /// Çanakkale ilçelerinin merkez koordinatları (son çare yedek).
  static const Map<String, GeoPoint> _canakkaleDistrictCenters = {
    'merkez': GeoPoint(40.1553, 26.4142),
    'kepez': GeoPoint(40.1058, 26.4059),
    'biga': GeoPoint(40.2281, 27.2422),
    'gelibolu': GeoPoint(40.4103, 26.6708),
    'çan': GeoPoint(40.0329, 27.0522),
    'ezine': GeoPoint(39.7867, 26.3347),
    'ayvacık': GeoPoint(39.6011, 26.4047),
    'bozcaada': GeoPoint(39.8358, 26.0706),
    'gökçeada': GeoPoint(40.2008, 25.9089),
    'bayramiç': GeoPoint(39.8128, 26.6114),
    'lapseki': GeoPoint(40.3442, 26.6856),
    'yenice': GeoPoint(39.9303, 27.2583),
    'eceabat': GeoPoint(40.1844, 26.3567),
  };

  /// Google Haritalar veya ham URL içindeki `lat,lng` çiftini ayıklar.
  static GeoPoint? parseCoordinatesFromUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final decoded = Uri.decodeFull(rawUrl.trim());
    final match = _coordPairRe.firstMatch(decoded);
    if (match == null) return null;
    final lat = double.tryParse(match.group(1)!);
    final lng = double.tryParse(match.group(2)!);
    if (lat == null || lng == null) return null;
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
    return GeoPoint(lat, lng);
  }

  /// Metin içindeki bilinen Çanakkale mekanı veya ilçe merkezinden koordinat bulur.
  static ({GeoPoint point, bool isExact})? resolveKnownCanakkaleLocation({
    String? venueName,
    String? businessName,
    String? address,
    String? district,
  }) {
    final combined = [
      venueName ?? '',
      businessName ?? '',
      address ?? '',
    ].join(' ').toLowerCase();

    for (final entry in _knownCanakkaleVenues.entries) {
      if (combined.contains(entry.key)) {
        return (point: entry.value, isExact: true);
      }
    }

    final dKey = (district ?? '').trim().toLowerCase();
    final distPoint = _canakkaleDistrictCenters[dKey];
    if (distPoint != null) {
      return (point: distPoint, isExact: false);
    }
    return null;
  }

  /// İki nokta arasındaki Haversine kuş uçuşu mesafesini (metre) döndürür.
  static double distanceMeters(GeoPoint a, GeoPoint b) {
    final dLat = _toRad(b.lat - a.lat);
    final dLng = _toRad(b.lng - a.lng);
    final lat1 = _toRad(a.lat);
    final lat2 = _toRad(b.lat);

    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
    return _earthRadiusMeters * c;
  }

  /// Gerçekçi şehir içi yürüme (~4.8 km/sa) ve araç (~28 km/sa) tahmini üretir.
  static TravelEstimate estimateTravel(GeoPoint from, GeoPoint to) {
    final straight = distanceMeters(from, to);
    final road = straight * _cityRoadFactor;
    final walkMin = math.max(1, (road / 80.0).round());
    final driveMin = math.max(1, (road / 466.7).round());
    return TravelEstimate(
      straightMeters: straight,
      roadMeters: road,
      walkingMinutes: walkMin,
      drivingMinutes: driveMin,
    );
  }

  static String formatDistance(double meters) {
    if (meters < 1000) {
      final rounded = (meters / 10).round() * 10;
      return '${math.max(10, rounded)} m';
    }
    final km = meters / 1000.0;
    return km >= 10 ? '${km.round()} km' : '${km.toStringAsFixed(1)} km';
  }

  static String formatMinutes(int minutes) {
    if (minutes < 60) return '$minutes dk';
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    if (rem == 0) return '$hours sa';
    return '$hours sa $rem dk';
  }

  static double _toRad(double deg) => deg * (math.pi / 180.0);
}
