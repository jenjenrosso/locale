import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../../../core/utils/geo_utils.dart';
import '../../cities/presentation/cities_providers.dart';
import '../domain/city_poi.dart';

/// Keşfet ekranı görünüm modu: Liste veya Harita.
enum DiscoverViewMode { list, map }

class DiscoverViewModeNotifier extends Notifier<DiscoverViewMode> {
  @override
  DiscoverViewMode build() => DiscoverViewMode.list;

  void setMode(DiscoverViewMode mode) => state = mode;

  void toggle() => state =
      state == DiscoverViewMode.list ? DiscoverViewMode.map : DiscoverViewMode.list;
}

final discoverViewModeProvider =
    NotifierProvider<DiscoverViewModeNotifier, DiscoverViewMode>(
  DiscoverViewModeNotifier.new,
);

/// Liste modunda "Yakınımdakiler" sıralama anahtarı.
class SortByNearestNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setEnabled(bool enabled) => state = enabled;
}

final sortByNearestProvider = NotifierProvider<SortByNearestNotifier, bool>(
  SortByNearestNotifier.new,
);

/// Konum alma sonucu (kullanıcıya anlaşılır geri bildirim için).
enum LocationRequestResult {
  granted,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  error,
}

/// Kullanıcının isteğe bağlı GPS konumu.
/// Uygulama açılışında izin istemez; yalnızca kullanıcı "Konumum" veya
/// "Yakınımdakiler" butonuna bastığında çalışır.
class UserLocationNotifier extends Notifier<GeoPoint?> {
  bool _loading = false;

  bool get isLoading => _loading;

  @override
  GeoPoint? build() => null;

  Future<LocationRequestResult> requestCurrentLocation() async {
    if (_loading) return LocationRequestResult.granted;
    _loading = true;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return LocationRequestResult.serviceDisabled;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return LocationRequestResult.permissionDenied;
      }
      if (permission == LocationPermission.deniedForever) {
        return LocationRequestResult.permissionDeniedForever;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      state = GeoPoint(pos.latitude, pos.longitude);
      return LocationRequestResult.granted;
    } catch (_) {
      // Son bilinen konum varsa onu dene
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          state = GeoPoint(last.latitude, last.longitude);
          return LocationRequestResult.granted;
        }
      } catch (_) {}
      return LocationRequestResult.error;
    } finally {
      _loading = false;
    }
  }
}

final userLocationProvider =
    NotifierProvider<UserLocationNotifier, GeoPoint?>(
  UserLocationNotifier.new,
);

/// Seçili şehre ait şehir noktaları (canlı Supabase `city_pois` + CDN statik OSM paketi).
final cityPoisProvider = FutureProvider<CityPoiBundle?>((ref) async {
  final cityId = ref.watch(selectedCityIdProvider);
  if (cityId == null || cityId.isEmpty) return null;
  final client = ref.watch(supabaseClientProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  return CityPoiBundle.loadLiveOrAsset(
    client: client,
    cityId: cityId,
    prefs: prefs,
  );
});
