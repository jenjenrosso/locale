import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Uygulama başlangıcında override edilen SharedPreferences provider'ı.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in ProviderScope',
  ),
);

/// Supabase istemcisi.
final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);

/// Supabase oturum değişiklik akışı.
final authStateChangesProvider = StreamProvider<AuthState>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client.auth.onAuthStateChange;
});

/// Aktif oturum açmış kullanıcı (giriş yoksa null).
final currentAuthUserProvider = Provider<User?>((ref) {
  // Oturum değişikliklerine abone olarak reactive güncellenir.
  final authEvent = ref.watch(authStateChangesProvider).asData?.value;
  if (authEvent != null) {
    return authEvent.session?.user;
  }
  return ref.watch(supabaseClientProvider).auth.currentUser;
});
