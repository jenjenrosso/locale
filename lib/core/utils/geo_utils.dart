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
