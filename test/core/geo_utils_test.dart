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
      cityId: 'izmir',
      sourceName: 'OpenStreetMap Katkıcıları',
      sourceLicense: 'ODbL',
      items: [
        CityPoi(
          id: 'bus_1',
          category: PoiCategory.busStop,
          name: 'Uzak Durak',
          subtitle: 'Durak No: 1',
          point: GeoPoint(38.4631, 27.2083),
        ),
        CityPoi(
          id: 'bus_2',
          category: PoiCategory.busStop,
          name: 'Konak Meydanı',
          subtitle: 'Durak No: 173',
          point: GeoPoint(38.4192, 27.1287),
        ),
        CityPoi(
          id: 'atm_1',
          category: PoiCategory.atm,
          name: 'Konak ATM',
          subtitle: 'ATM',
          point: GeoPoint(38.4191, 27.1286),
        ),
      ],
    );

    final nearest = bundle.findNearest(
      origin: const GeoPoint(38.4189, 27.1285),
      category: PoiCategory.busStop,
    );
    expect(nearest, isNotNull);
    expect(nearest!.poi.name, 'Konak Meydanı');
    expect(nearest.estimate.straightMeters, lessThan(100));
  });
}
