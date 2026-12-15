import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/business_categories.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../cities/presentation/cities_providers.dart';
import '../data/feed_repository.dart';
import '../domain/feed_post.dart';

final feedRepositoryProvider = Provider<FeedRepository>((ref) {
  return FeedRepository(ref.watch(supabaseClientProvider));
});

class FeedSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) => state = query;
}

final feedSearchQueryProvider =
    NotifierProvider<FeedSearchQueryNotifier, String>(
  FeedSearchQueryNotifier.new,
);

class SelectedDistrictNotifier extends Notifier<String?> {
  @override
  String? build() {
    // Şehir değiştiğinde ilçe filtresi sıfırlanır.
    ref.watch(selectedCityIdProvider);
    return null;
  }

  void select(String? district) {
    state = district;
  }
}

final selectedDistrictProvider =
    NotifierProvider<SelectedDistrictNotifier, String?>(
  SelectedDistrictNotifier.new,
);

class SelectedBusinessCategoryNotifier extends Notifier<BusinessCategory?> {
  @override
  BusinessCategory? build() => null;

  void select(BusinessCategory? category) => state = category;
}

final selectedBusinessCategoryProvider =
    NotifierProvider<SelectedBusinessCategoryNotifier, BusinessCategory?>(
  SelectedBusinessCategoryNotifier.new,
);

class EventDateFilterNotifier extends Notifier<EventDateFilter> {
  @override
  EventDateFilter build() => EventDateFilter.all;

  void select(EventDateFilter filter) => state = filter;
}

final selectedEventDateFilterProvider =
    NotifierProvider<EventDateFilterNotifier, EventDateFilter>(
  EventDateFilterNotifier.new,
);

class EventPriceFilterNotifier extends Notifier<EventPriceFilter> {
  @override
  EventPriceFilter build() => EventPriceFilter.all;

  void select(EventPriceFilter filter) => state = filter;
}

final selectedEventPriceFilterProvider =
    NotifierProvider<EventPriceFilterNotifier, EventPriceFilter>(
  EventPriceFilterNotifier.new,
);

class EventTopicFilterNotifier extends Notifier<EventTopicFilter?> {
  @override
  EventTopicFilter? build() => null;

  void select(EventTopicFilter? topic) => state = topic;
}

final selectedEventTopicFilterProvider =
    NotifierProvider<EventTopicFilterNotifier, EventTopicFilter?>(
  EventTopicFilterNotifier.new,
);

class AnnouncementAudienceFilterNotifier
    extends Notifier<AnnouncementAudienceFilter> {
  @override
  AnnouncementAudienceFilter build() => AnnouncementAudienceFilter.all;

  void select(AnnouncementAudienceFilter filter) => state = filter;
}

final selectedAnnouncementAudienceFilterProvider = NotifierProvider<
    AnnouncementAudienceFilterNotifier, AnnouncementAudienceFilter>(
  AnnouncementAudienceFilterNotifier.new,
);

class WorkTypeFilterNotifier extends Notifier<WorkType?> {
  @override
  WorkType? build() => null;

  void select(WorkType? workType) => state = workType;
}

final selectedWorkTypeFilterProvider =
    NotifierProvider<WorkTypeFilterNotifier, WorkType?>(
  WorkTypeFilterNotifier.new,
);

/// Aynı oturumda görüntülenme sayacı artırılmış ilanların kimlikleri.
class ViewedPostsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  bool markViewedIfFirst(String postId) {
    if (state.contains(postId)) return false;
    state = {...state, postId};
    return true;
  }
}

final viewedPostsProvider = NotifierProvider<ViewedPostsNotifier, Set<String>>(
  ViewedPostsNotifier.new,
);

/// Sayfalı keşfet akışı durumu.
class FeedListState {
  const FeedListState({
    required this.items,
    required this.page,
    required this.hasMore,
    this.isLoadingMore = false,
  });

  final List<FeedPost> items;
  final int page;
  final bool hasMore;
  final bool isLoadingMore;

  FeedListState copyWith({
    List<FeedPost>? items,
    int? page,
    bool? hasMore,
    bool? isLoadingMore,
  }) {
    return FeedListState(
      items: items ?? this.items,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

class FeedListNotifier extends AsyncNotifier<FeedListState> {
  FeedListNotifier(this.postType);

  final PostType postType;

  @override
  Future<FeedListState> build() async {
    final cityId = ref.watch(selectedCityIdProvider);
    if (cityId == null || cityId.isEmpty) {
      return const FeedListState(items: [], page: 0, hasMore: false);
    }

    if (postType == PostType.announcement) {
      // Giriş/çıkış yapıldığında üyelere özel duyurular otomatik yenilenir.
      ref.watch(currentAuthUserProvider);
    }

    final district = ref.watch(selectedDistrictProvider);
    final businessCategory = ref.watch(selectedBusinessCategoryProvider);
    final eventDateFilter = postType == PostType.event
        ? ref.watch(selectedEventDateFilterProvider)
        : EventDateFilter.all;
    final eventPriceFilter = postType == PostType.event
        ? ref.watch(selectedEventPriceFilterProvider)
        : EventPriceFilter.all;
    final eventTopicFilter = postType == PostType.event
        ? ref.watch(selectedEventTopicFilterProvider)
        : null;
    final announcementAudienceFilter = postType == PostType.announcement
        ? ref.watch(selectedAnnouncementAudienceFilterProvider)
        : AnnouncementAudienceFilter.all;
    final workType = postType == PostType.job
        ? ref.watch(selectedWorkTypeFilterProvider)
        : null;
    final searchQuery = ref.watch(feedSearchQueryProvider);

    final repo = ref.watch(feedRepositoryProvider);
    final items = await repo.fetchFeedPosts(
      cityId: cityId,
      type: postType,
      district: district,
      businessCategory: businessCategory,
      eventDateFilter: eventDateFilter,
      eventPriceFilter: eventPriceFilter,
      eventTopicFilter: eventTopicFilter,
      announcementAudienceFilter: announcementAudienceFilter,
      workType: workType,
      searchQuery: searchQuery,
      page: 0,
    );

    return FeedListState(
      items: items,
      page: 0,
      hasMore: items.length >= FeedRepository.pageSize,
    );
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;

    final cityId = ref.read(selectedCityIdProvider);
    if (cityId == null || cityId.isEmpty) return;

    state = AsyncData(current.copyWith(isLoadingMore: true));
    try {
      final nextPage = current.page + 1;
      final more = await ref.read(feedRepositoryProvider).fetchFeedPosts(
            cityId: cityId,
            type: postType,
            district: ref.read(selectedDistrictProvider),
            businessCategory: ref.read(selectedBusinessCategoryProvider),
            eventDateFilter: postType == PostType.event
                ? ref.read(selectedEventDateFilterProvider)
                : EventDateFilter.all,
            eventPriceFilter: postType == PostType.event
                ? ref.read(selectedEventPriceFilterProvider)
                : EventPriceFilter.all,
            eventTopicFilter: postType == PostType.event
                ? ref.read(selectedEventTopicFilterProvider)
                : null,
            announcementAudienceFilter: postType == PostType.announcement
                ? ref.read(selectedAnnouncementAudienceFilterProvider)
                : AnnouncementAudienceFilter.all,
            workType: postType == PostType.job
                ? ref.read(selectedWorkTypeFilterProvider)
                : null,
            searchQuery: ref.read(feedSearchQueryProvider),
            page: nextPage,
          );

      state = AsyncData(
        current.copyWith(
          items: [...current.items, ...more],
          page: nextPage,
          hasMore: more.length >= FeedRepository.pageSize,
          isLoadingMore: false,
        ),
      );
    } catch (_) {
      state = AsyncData(current.copyWith(isLoadingMore: false));
    }
  }
}

final feedListProvider =
    AsyncNotifierProvider.family<FeedListNotifier, FeedListState, PostType>(
  FeedListNotifier.new,
);

final postDetailProvider = FutureProvider.family<FeedPost?, String>(
  (ref, postId) async {
    return ref.watch(feedRepositoryProvider).fetchPostById(postId);
  },
);

final businessActivePostsProvider =
    FutureProvider.family<List<FeedPost>, String>(
  (ref, businessId) async {
    return ref.watch(feedRepositoryProvider).fetchPostsByBusiness(businessId);
  },
);
