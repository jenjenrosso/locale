import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../cities/presentation/cities_providers.dart';
import '../../feed/domain/feed_post.dart';
import '../data/profile_repository.dart';
import '../domain/user_profile.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.watch(supabaseClientProvider));
});

final userProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final user = ref.watch(currentAuthUserProvider);
  if (user == null) return null;
  return ref.watch(profileRepositoryProvider).fetchProfile(user.id);
});

class SavedPostIdsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final user = ref.watch(currentAuthUserProvider);
    if (user == null) return <String>{};
    return ref.watch(profileRepositoryProvider).fetchSavedPostIds(user.id);
  }

  /// İlanı kaydeder veya kayıttan çıkarır. Giriş yapılmamışsa `false` döner.
  Future<bool> toggle(String postId) async {
    final user = ref.read(currentAuthUserProvider);
    if (user == null) return false;

    final current = state.asData?.value ?? <String>{};
    final wasSaved = current.contains(postId);
    final updated = Set<String>.from(current);
    if (wasSaved) {
      updated.remove(postId);
    } else {
      updated.add(postId);
    }

    // İyimser güncelleme (optimistic UI)
    state = AsyncData(updated);

    try {
      await ref.read(profileRepositoryProvider).toggleSavedPost(
            userId: user.id,
            postId: postId,
            currentlySaved: wasSaved,
          );
      ref.invalidate(savedFeedPostsProvider);

      if (!wasSaved) {
        await ref
            .read(notificationServiceProvider)
            .maybePromptPermissionOnFirstSave(
              cityId: ref.read(selectedCityIdProvider),
            );
      }
      return true;
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }
}

final savedPostIdsProvider =
    AsyncNotifierProvider<SavedPostIdsNotifier, Set<String>>(
  SavedPostIdsNotifier.new,
);

final savedFeedPostsProvider = FutureProvider<List<FeedPost>>((ref) async {
  final user = ref.watch(currentAuthUserProvider);
  if (user == null) return const [];
  return ref.watch(profileRepositoryProvider).fetchSavedFeedPosts(user.id);
});
