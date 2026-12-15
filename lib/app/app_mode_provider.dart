import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/supabase/supabase_provider.dart';
import '../features/business/presentation/business_providers.dart';
import '../features/profile/presentation/profile_providers.dart';

const String _kAppModePrefKey = 'locale_app_mode';

/// Uygulamanın 3 tamamen ayrı çalışma arayüzü:
/// 1. `individual` — Bireysel şehir keşif arayüzü
/// 2. `business`   — Onaylı kurumsal hesaplar için işletme arayüzü
/// 3. `admin`      — Uygulama yöneticisi için analiz ve moderasyon arayüzü
enum AppMode {
  individual,
  business,
  admin;

  bool get isIndividual => this == AppMode.individual;
  bool get isBusiness => this == AppMode.business;
  bool get isAdmin => this == AppMode.admin;
}

class AppModeNotifier extends Notifier<AppMode> {
  @override
  AppMode build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(_kAppModePrefKey);
    return switch (raw) {
      'business' => AppMode.business,
      'admin' => AppMode.admin,
      _ => AppMode.individual,
    };
  }

  Future<void> setMode(AppMode mode) async {
    if (state == mode) return;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_kAppModePrefKey, mode.name);
    state = mode;
  }

  Future<void> switchToIndividual() => setMode(AppMode.individual);
  Future<void> switchToBusiness() => setMode(AppMode.business);
  Future<void> switchToAdmin() => setMode(AppMode.admin);
}

final selectedAppModeProvider = NotifierProvider<AppModeNotifier, AppMode>(
  AppModeNotifier.new,
);

/// Yetkiye göre doğrulanmış etkin arayüz modu.
/// Yetki yoksa veya oturum kapalıysa güvenli şekilde `AppMode.individual` döner.
final effectiveAppModeProvider = Provider<AppMode>((ref) {
  final requested = ref.watch(selectedAppModeProvider);
  if (requested == AppMode.individual) return AppMode.individual;

  final user = ref.watch(currentAuthUserProvider);
  if (user == null) return AppMode.individual;

  if (requested == AppMode.admin) {
    final profile = ref.watch(userProfileProvider).asData?.value;
    if (profile != null && profile.isAdmin) {
      return AppMode.admin;
    }
    return AppMode.individual;
  }

  if (requested == AppMode.business) {
    final myBusiness = ref.watch(myBusinessProvider).asData?.value;
    if (myBusiness != null && myBusiness.isApproved) {
      return AppMode.business;
    }
    return AppMode.individual;
  }

  return AppMode.individual;
});
