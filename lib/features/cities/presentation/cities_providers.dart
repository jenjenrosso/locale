import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../profile/data/profile_repository.dart';
import '../data/cities_repository.dart';
import '../domain/city.dart';

const String _kSelectedCityPrefKey = 'selected_city_id';

final citiesRepositoryProvider = Provider<CitiesRepository>((ref) {
  return CitiesRepository(ref.watch(supabaseClientProvider));
});

final citiesListProvider = FutureProvider<List<City>>((ref) async {
  return ref.watch(citiesRepositoryProvider).fetchCities();
});

class SelectedCityNotifier extends Notifier<String?> {
  @override
  String? build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getString(_kSelectedCityPrefKey);
  }

  Future<void> selectCity(String cityId) async {
    final previous = state;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_kSelectedCityPrefKey, cityId);
    state = cityId;

    // FCM topic aboneliklerini yeni şehre göre güncelle.
    await ref.read(notificationServiceProvider).syncCityChange(
          oldCityId: previous,
          newCityId: cityId,
        );

    // Kullanıcı giriş yapmışsa profilindeki seçili şehri de senkronize et.
    final user = ref.read(currentAuthUserProvider);
    if (user != null) {
      try {
        await ProfileRepository(
          ref.read(supabaseClientProvider),
        ).updateSelectedCity(user.id, cityId);
      } catch (_) {
        // Ağ hatasında yerel şehir seçimi korunur.
      }
    }
  }
}

final selectedCityIdProvider = NotifierProvider<SelectedCityNotifier, String?>(
  SelectedCityNotifier.new,
);

/// Seçili şehrin tam `City` nesnesi (ilçe listesi dahil).
final selectedCityProvider = Provider<City?>((ref) {
  final cityId = ref.watch(selectedCityIdProvider);
  if (cityId == null) return null;
  final cities = ref.watch(citiesListProvider).asData?.value;
  if (cities == null) return null;
  for (final city in cities) {
    if (city.id == cityId) return city;
  }
  return null;
});
