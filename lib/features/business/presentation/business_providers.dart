import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/business_categories.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/utils/image_uploader.dart';
import '../../cities/presentation/cities_providers.dart';
import '../../feed/presentation/feed_providers.dart';
import '../data/business_repository.dart';
import '../data/business_review_repository.dart';
import '../data/community_membership_repository.dart';
import '../domain/business.dart';
import '../domain/business_post.dart';
import '../domain/business_review.dart';
import '../domain/community_member.dart';
import '../domain/event_rsvp.dart';

final businessRepositoryProvider = Provider<BusinessRepository>((ref) {
  return BusinessRepository(ref.watch(supabaseClientProvider));
});

final businessReviewRepositoryProvider =
    Provider<BusinessReviewRepository>((ref) {
  return BusinessReviewRepository(ref.watch(supabaseClientProvider));
});

final communityMembershipRepositoryProvider =
    Provider<CommunityMembershipRepository>((ref) {
  return CommunityMembershipRepository(ref.watch(supabaseClientProvider));
});

final imageUploaderProvider = Provider<ImageUploader>((ref) {
  return ImageUploader(ref.watch(supabaseClientProvider));
});

final businessByIdProvider = FutureProvider.family<Business?, String>(
  (ref, businessId) async {
    return ref.watch(businessRepositoryProvider).fetchBusinessById(businessId);
  },
);

/// Seçili şehirdeki tüm onaylı topluluk ve işletmelerin dizini.
final approvedBusinessesByCityProvider = FutureProvider<List<Business>>(
  (ref) async {
    final cityId = ref.watch(selectedCityIdProvider);
    if (cityId == null || cityId.isEmpty) return const [];
    return ref
        .watch(businessRepositoryProvider)
        .fetchApprovedBusinessesByCity(cityId);
  },
);

/// Seçili şehirdeki toplulukların aktif üye sayıları (`businessId -> count`).
final cityBusinessMemberCountsProvider = FutureProvider<Map<String, int>>(
  (ref) async {
    final cityId = ref.watch(selectedCityIdProvider);
    if (cityId == null || cityId.isEmpty) return const {};
    return ref
        .watch(communityMembershipRepositoryProvider)
        .fetchCityMemberCounts(cityId);
  },
);

/// Tek bir topluluğun aktif üye sayısı.
final businessMemberCountProvider = FutureProvider.family<int, String>(
  (ref, businessId) async {
    return ref
        .watch(communityMembershipRepositoryProvider)
        .fetchBusinessMemberCount(businessId);
  },
);

/// Tek bir topluluğun yayında olan "Sadece Üyelere" duyuru sayısı.
final businessMembersOnlyPostCountProvider = FutureProvider.family<int, String>(
  (ref, businessId) async {
    return ref
        .watch(communityMembershipRepositoryProvider)
        .fetchMembersOnlyPostCount(businessId);
  },
);

/// İşletmenin doğrulanmış ziyaretçi puan özeti (1-5 yıldız + hızlı etiketler).
final businessRatingSummaryProvider =
    FutureProvider.family<BusinessRatingSummary, String>(
  (ref, businessId) async {
    final user = ref.watch(currentAuthUserProvider);
    return ref
        .watch(businessReviewRepositoryProvider)
        .fetchRatingSummary(businessId, currentUserId: user?.id);
  },
);

/// Giriş yapmış kullanıcının (varsa) kendi kurumsal hesabı.
final myBusinessProvider = FutureProvider<Business?>((ref) async {
  final user = ref.watch(currentAuthUserProvider);
  if (user == null) return null;
  return ref.watch(businessRepositoryProvider).fetchMyBusiness(user.id);
});

/// İşletme sahibine ait sabit QR puanlama anahtarı.
final myBusinessQrTokenProvider = FutureProvider<String?>((ref) async {
  final business = await ref.watch(myBusinessProvider.future);
  if (business == null || !business.isApproved) return null;
  return ref
      .watch(businessReviewRepositoryProvider)
      .getOrCreateQrToken(business.id);
});

/// İşletme panelinde gösterilen tüm ilanlar (yayında + süresi dolmuş + kapatılmış + kaldırılmış).
final myBusinessPostsProvider = FutureProvider<List<BusinessPost>>((ref) async {
  final business = await ref.watch(myBusinessProvider.future);
  if (business == null) return const [];
  return ref.watch(businessRepositoryProvider).fetchMyPosts(business.id);
});

/// İşletme sahibinin doğrulanmış QR ziyaret (check-in) sayısı.
final myBusinessCheckinCountProvider = FutureProvider<int>((ref) async {
  final business = await ref.watch(myBusinessProvider.future);
  if (business == null || !business.isApproved) return 0;
  return ref
      .watch(businessReviewRepositoryProvider)
      .fetchBusinessCheckinCount(business.id);
});

/// Topluluk yöneticisinin onay bekleyen talepleri ve aktif üyeleri.
final myBusinessMembersProvider =
    FutureProvider<List<CommunityMember>>((ref) async {
  final business = await ref.watch(myBusinessProvider.future);
  if (business == null || !business.isApproved) return const [];
  return ref
      .watch(communityMembershipRepositoryProvider)
      .fetchMyBusinessMembers(business.id);
});

/// Kullanıcının topluluk üyelik durumları (`businessId -> active | pending | removed`).
class MyCommunityMembershipsNotifier
    extends AsyncNotifier<Map<String, CommunityMembershipStatus>> {
  @override
  Future<Map<String, CommunityMembershipStatus>> build() async {
    final user = ref.watch(currentAuthUserProvider);
    if (user == null) return const {};
    return ref
        .watch(communityMembershipRepositoryProvider)
        .fetchMyMemberships(user.id);
  }

  /// Topluluğa katılır (`open` -> `active`, `approval` -> `pending`).
  Future<CommunityMembershipStatus> join(String businessId) async {
    final user = ref.read(currentAuthUserProvider);
    if (user == null) return CommunityMembershipStatus.none;

    final repo = ref.read(communityMembershipRepositoryProvider);
    final resultStatus = await repo.joinCommunity(businessId);

    final current = Map<String, CommunityMembershipStatus>.from(
      state.asData?.value ?? const {},
    );
    current[businessId] = resultStatus;
    state = AsyncData(current);

    ref.invalidate(businessMemberCountProvider(businessId));
    ref.invalidate(cityBusinessMemberCountsProvider);
    ref.invalidate(businessActivePostsProvider(businessId));
    ref.invalidate(communityChatLinkProvider(businessId));
    ref.invalidate(feedListProvider(PostType.announcement));
    return resultStatus;
  }

  /// Topluluktan ayrılır veya bekleyen katılım talebini iptal eder.
  Future<void> leave(String businessId) async {
    final user = ref.read(currentAuthUserProvider);
    if (user == null) return;

    final current = Map<String, CommunityMembershipStatus>.from(
      state.asData?.value ?? const {},
    );
    final previous = current[businessId];
    current.remove(businessId);
    state = AsyncData(current);

    try {
      await ref
          .read(communityMembershipRepositoryProvider)
          .leaveCommunity(businessId);
      ref.invalidate(businessMemberCountProvider(businessId));
      ref.invalidate(cityBusinessMemberCountsProvider);
      ref.invalidate(businessActivePostsProvider(businessId));
      ref.invalidate(communityChatLinkProvider(businessId));
      ref.invalidate(feedListProvider(PostType.announcement));
    } catch (_) {
      if (previous != null) {
        current[businessId] = previous;
        state = AsyncData(current);
      }
      rethrow;
    }
  }
}

final myCommunityMembershipsProvider = AsyncNotifierProvider<
    MyCommunityMembershipsNotifier, Map<String, CommunityMembershipStatus>>(
  MyCommunityMembershipsNotifier.new,
);

/// Etkinlik "Katılıyorum" (RSVP) özeti (kişi sayısı + mevcut kullanıcı durumu).
final eventRsvpSummaryProvider =
    FutureProvider.family<EventRsvpSummary, String>((ref, postId) async {
  // Kullanıcı giriş/çıkış yaptığında isGoing bilgisini otomatik yenile.
  ref.watch(currentAuthUserProvider);
  return ref
      .watch(communityMembershipRepositoryProvider)
      .fetchEventRsvpSummary(postId);
});

/// Topluluk yöneticisinin gördüğü etkinlik katılımcı listesi.
final eventAttendeesProvider =
    FutureProvider.family<List<EventAttendee>, String>((ref, postId) async {
  return ref
      .watch(communityMembershipRepositoryProvider)
      .fetchEventAttendees(postId);
});

/// Topluluk panelindeki her etkinlik için toplam RSVP sayıları (`postId -> count`).
final myBusinessEventRsvpCountsProvider =
    FutureProvider<Map<String, int>>((ref) async {
  final business = await ref.watch(myBusinessProvider.future);
  if (business == null || !business.isApproved) return const {};
  return ref
      .watch(communityMembershipRepositoryProvider)
      .fetchBusinessEventRsvpCounts(business.id);
});

/// Sadece onaylı üyelere açık sohbet grubu linki (üye olmayanda url=null, hasLink=true/false).
final communityChatLinkProvider =
    FutureProvider.family<CommunityChatLink, String>((ref, businessId) async {
  ref.watch(currentAuthUserProvider);
  return ref
      .watch(communityMembershipRepositoryProvider)
      .fetchCommunityChatLink(businessId);
});

/// Kullanıcının takip ettiği işletmelerin ID kümesi (geriye dönük uyumluluk).
class FollowedBusinessIdsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final user = ref.watch(currentAuthUserProvider);
    if (user == null) return <String>{};
    return ref
        .watch(businessReviewRepositoryProvider)
        .fetchFollowedBusinessIds(user.id);
  }

  Future<void> toggle(String businessId) async {
    final user = ref.read(currentAuthUserProvider);
    if (user == null) return;
    final current = state.asData?.value ?? <String>{};
    final isFollowing = current.contains(businessId);

    final next = {...current};
    if (isFollowing) {
      next.remove(businessId);
    } else {
      next.add(businessId);
    }
    state = AsyncData(next);

    try {
      final repo = ref.read(businessReviewRepositoryProvider);
      if (isFollowing) {
        await repo.unfollowBusiness(userId: user.id, businessId: businessId);
      } else {
        await repo.followBusiness(userId: user.id, businessId: businessId);
      }
    } catch (e) {
      state = AsyncData(current);
      rethrow;
    }
  }
}

final followedBusinessIdsProvider =
    AsyncNotifierProvider<FollowedBusinessIdsNotifier, Set<String>>(
  FollowedBusinessIdsNotifier.new,
);
