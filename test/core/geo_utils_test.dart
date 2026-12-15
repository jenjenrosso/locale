import 'package:flutter_test/flutter_test.dart';
import 'package:locale/core/utils/geo_utils.dart';
import 'package:locale/features/feed/domain/city_poi.dart';

void main() {
  test('Google Maps URL koordinatlarını doğru ayıklar', () {
    final p1 = GeoUtils.parseCoordinatesFromUrl(
      'https://maps.google.com/?q=40.1553,26.4142',
    );
    expect(p1, isNotNull);
    expect(p1!.lat, closeTo(40.1553, 0.0001));
    expect(p1.lng, closeTo(26.4142, 0.0001));

    final p2 = GeoUtils.parseCoordinatesFromUrl(
      'https://www.google.com/maps/place/Kordon/@40.1544,26.4038,17z',
    );
    expect(p2, isNotNull);
    expect(p2!.lat, closeTo(40.1544, 0.0001));
    expect(p2.lng, closeTo(26.4038, 0.0001));

    expect(GeoUtils.parseCoordinatesFromUrl('https://maps.google.com'), isNull);
  });

  test('Bilinen Çanakkale kültür mekanları kesin koordinatla eşleşir', () {
    final mildon = GeoUtils.resolveKnownCanakkaleLocation(
      venueName: 'Turhan Mildon Kültür ve Sanat Merkezi',
      district: 'Kepez',
    );
    expect(mildon, isNotNull);
    expect(mildon!.isExact, isTrue);
    expect(mildon.point.lat, closeTo(40.1066, 0.01));

    final fallback = GeoUtils.resolveKnownCanakkaleLocation(
      venueName: 'Bilinmeyen Yeni Mekan',
      district: 'Biga',
    );
    expect(fallback, isNotNull);
    expect(fallback!.isExact, isFalse);
  });

  test('Haversine mesafe ve yürüme/araç süre tahmini tutarlı çalışır', () {
    const kordon = GeoPoint(40.1544, 26.4038);
    const kentMuzesi = GeoPoint(40.1486, 26.4024);

    final estimate = GeoUtils.estimateTravel(kordon, kentMuzesi);
    expect(estimate.straightMeters, greaterThan(500));
    expect(estimate.straightMeters, lessThan(900));
    expect(estimate.walkingMinutes, greaterThanOrEqualTo(6));
    expect(estimate.walkingMinutes, lessThanOrEqualTo(15));
    expect(estimate.drivingMinutes, lessThanOrEqualTo(estimate.walkingMinutes));
    expect(estimate.distanceLabel, contains('m'));
  });

  test('CityPoiBundle.findNearest en yakın otobüs durağını bulur', () {
    const bundle = CityPoiBundle(
      cityId: 'canakkale',
      sourceName: 'Çanakkale Belediyesi Açık Veri Portalı',
      sourceLicense: 'Çanakkale Açık Veri Lisansı',
      items: [
        CityPoi(
          id: 'bus_1',
          category: PoiCategory.busStop,
          name: 'Uzak Durak',
          subtitle: 'Durak No: 1',
          point: GeoPoint(40.1631, 26.4683),
        ),
        CityPoi(
          id: 'bus_2',
          category: PoiCategory.busStop,
          name: 'Çanakkale Lisesi',
          subtitle: 'Durak No: 173',
          point: GeoPoint(40.1488, 26.4193),
        ),
        CityPoi(
          id: 'wifi_1',
          category: PoiCategory.wifi,
          name: 'Kordon Wi-Fi',
          subtitle: 'Ücretsiz Wi-Fi',
          point: GeoPoint(40.1487, 26.4192),
        ),
      ],
    );

    final nearest = bundle.findNearest(
      origin: const GeoPoint(40.1486, 26.4188),
      category: PoiCategory.busStop,
    );
    expect(nearest, isNotNull);
    expect(nearest!.poi.name, 'Çanakkale Lisesi');
    expect(nearest.estimate.straightMeters, lessThan(100));
  });
}
