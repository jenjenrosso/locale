import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/supabase/supabase_provider.dart';
import '../features/business/presentation/business_providers.dart';

const String _kAppModePrefKey = 'locale_app_mode';

/// Uygulamanın çalışma modu: Bireysel keşif arayüzü veya Kurumsal işletme arayüzü.
enum AppMode {
  individual,
  business;

  bool get isBusiness => this == AppMode.business;
  bool get isIndividual => this == AppMode.individual;
}

class AppModeNotifier extends Notifier<AppMode> {
  @override
  AppMode build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(_kAppModePrefKey);
    return raw == 'business' ? AppMode.business : AppMode.individual;
  }

  Future<void> setMode(AppMode mode) async {
    if (state == mode) return;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(
      _kAppModePrefKey,
      mode == AppMode.business ? 'business' : 'individual',
    );
    state = mode;
  }

  Future<void> switchToBusiness() => setMode(AppMode.business);
  Future<void> switchToIndividual() => setMode(AppMode.individual);
}

final selectedAppModeProvider = NotifierProvider<AppModeNotifier, AppMode>(
  AppModeNotifier.new,
);

/// Kullanıcının gerçekten kurumsal modda olup olamayacağını belirleyen etkin mod.
/// Giriş yoksa veya kurumsal hesap onaylı değilse her zaman `AppMode.individual` döner.
final effectiveAppModeProvider = Provider<AppMode>((ref) {
  final requested = ref.watch(selectedAppModeProvider);
  if (requested == AppMode.individual) return AppMode.individual;

  final user = ref.watch(currentAuthUserProvider);
  if (user == null) return AppMode.individual;

  final myBusiness = ref.watch(myBusinessProvider).asData?.value;
  if (myBusiness != null && myBusiness.isApproved) {
    return AppMode.business;
  }
  return AppMode.individual;
});
