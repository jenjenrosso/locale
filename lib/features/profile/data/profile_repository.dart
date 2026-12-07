import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../feed/domain/feed_post.dart';
import '../domain/user_profile.dart';

class ProfileRepository {
  ProfileRepository(this._client);

  final SupabaseClient _client;
  static bool _googleInitialized = false;

  Future<UserProfile?> fetchProfile(String userId) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (row == null) return null;
    return UserProfile.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> updateSelectedCity(String userId, String cityId) async {
    await _client
        .from('profiles')
        .update({'selected_city_id': cityId})
        .eq('id', userId);
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
  }) async {
    return _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': fullName.trim()},
      emailRedirectTo: kIsWeb
          ? 'https://jenjenrosso.github.io/locale/'
          : 'io.locale.app://login-callback',
    );
  }

  /// GOOGLE_WEB_CLIENT_ID tanımlıysa yerel Google Sign-In akışını kullanır;
  /// aksi halde Supabase OAuth tarayıcı akışına geri döner.
  Future<void> signInWithGoogle() async {
    if (AppConfig.googleWebClientId.isEmpty) {
      await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'io.locale.app://login-callback',
      );
      return;
    }

    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize(
        serverClientId: AppConfig.googleWebClientId,
      );
      _googleInitialized = true;
    }

    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw Exception('Google kimlik doğrulama belirteci alınamadı.');
    }

    final authz = await account.authorizationClient.authorizationForScopes(
      const ['email', 'profile'],
    );

    await _client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: authz?.accessToken,
    );
  }

  Future<void> signOut() async {
    try {
      if (_googleInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (_) {
      // Google oturumu yoksa yok say.
    }
    await _client.auth.signOut();
  }

  Future<void> deleteMyAccount() async {
    await _client.rpc('delete_my_account');
    await signOut();
  }

  Future<Set<String>> fetchSavedPostIds(String userId) async {
    final rows = await _client
        .from('saved_posts')
        .select('post_id')
        .eq('user_id', userId);

    return (rows as List<dynamic>)
        .map((r) => (r as Map)['post_id'] as String)
        .toSet();
  }

  /// Kullanıcının kaydettiği ilanlar arasından yalnızca hâlâ aktif olanları döndürür.
  Future<List<FeedPost>> fetchSavedFeedPosts(String userId) async {
    final savedIds = await fetchSavedPostIds(userId);
    if (savedIds.isEmpty) return const [];

    final rows = await _client
        .from('feed_posts')
        .select()
        .inFilter('id', savedIds.toList())
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((row) => FeedPost.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<void> toggleSavedPost({
    required String userId,
    required String postId,
    required bool currentlySaved,
  }) async {
    if (currentlySaved) {
      await _client
          .from('saved_posts')
          .delete()
          .eq('user_id', userId)
          .eq('post_id', postId);
    } else {
      await _client.from('saved_posts').upsert({
        'user_id': userId,
        'post_id': postId,
      });
    }
  }
}
