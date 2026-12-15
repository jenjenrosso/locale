import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/constants/business_categories.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/utils/geo_utils.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/loading_skeleton.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../cities/presentation/cities_providers.dart';
import '../../profile/presentation/auth_sheet.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/feed_post.dart';
import 'feed_providers.dart';
import 'location_providers.dart';
import 'widgets/discover_map_view.dart';
import 'widgets/feed_filter_sheet.dart';
import 'widgets/post_card.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  static const _tabs = PostType.activeUiTypes;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedCity = ref.watch(selectedCityProvider);
    final selectedCityId = ref.watch(selectedCityIdProvider);
    final viewMode = ref.watch(discoverViewModeProvider);
    final theme = Theme.of(context);

    final cityLabel = selectedCity?.name ??
        (selectedCityId == 'canakkale'
            ? 'Çanakkale'
            : (selectedCityId ?? 'Şehir Seç'));
    final isMapMode = viewMode == DiscoverViewMode.map;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            // Sol üstte marka logosu
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipOval(
                  child: Image.asset(
                    'assets/icon/locale_logo.png',
                    width: 34,
                    height: 34,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  AppStrings.appName.toLowerCase(),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            const Spacer(),
            // Şehir seçici hap buton
            InkWell(
              onTap: () => context.push('/select-city?allowBack=1'),
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFFDCD2C8),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.place_rounded,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      cityLabel,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 17,
                      color: theme.colorScheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottom: isMapMode
            ? null
            : TabBar(
                controller: _tabController,
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
                tabs: [
                  for (final type in _tabs) Tab(text: type.tabLabel),
                ],
              ),
      ),
      body: isMapMode
          ? DiscoverMapView(
              activeTabType: _tabs[_tabController.index],
            )
          : ResponsiveCenter(
              child: TabBarView(
                controller: _tabController,
                children: [
                  for (final type in _tabs) _FeedTabBody(postType: type),
                ],
              ),
            ),
    );
  }
}

class _FeedTabBody extends ConsumerStatefulWidget {
  const _FeedTabBody({required this.postType});

  final PostType postType;

  @override
  ConsumerState<_FeedTabBody> createState() => _FeedTabBodyState();
}

class _FeedTabBodyState extends ConsumerState<_FeedTabBody>
    with AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 280) {
      ref.read(feedListProvider(widget.postType).notifier).loadMore();
    }
  }

  Future<void> _onToggleSave(String postId) async {
    final user = ref.read(currentAuthUserProvider);
    if (user == null) {
      if (!mounted) return;
      await showAuthSheet(
        context,
        message: AppStrings.loginRequiredToSave,
      );
      return;
    }

    try {
      await ref.read(savedPostIdsProvider.notifier).toggle(postId);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kaydetme işlemi başarısız: $e')),
      );
    }
  }

  void _onBusinessCta() {
    final user = ref.read(currentAuthUserProvider);
    if (user == null) {
      showAuthSheet(
        context,
        message: 'Kurumsal başvuru için önce giriş yapmalısın.',
      );
      return;
    }
    context.push('/business-apply');
  }

  void _clearTabFilters() {
    ref.read(feedSearchQueryProvider.notifier).setQuery('');
    ref.read(selectedDistrictProvider.notifier).select(null);
    ref.read(selectedBusinessCategoryProvider.notifier).select(null);
    ref.read(sortByNearestProvider.notifier).setEnabled(false);
    if (widget.postType == PostType.event) {
      ref
          .read(selectedEventDateFilterProvider.notifier)
          .select(EventDateFilter.all);
      ref
          .read(selectedEventPriceFilterProvider.notifier)
          .select(EventPriceFilter.all);
      ref.read(selectedEventTopicFilterProvider.notifier).select(null);
    } else if (widget.postType == PostType.announcement) {
      ref
          .read(selectedAnnouncementAudienceFilterProvider.notifier)
          .select(AnnouncementAudienceFilter.all);
    }
  }

  bool _hasActiveFilters() {
    if (ref.watch(feedSearchQueryProvider).trim().isNotEmpty) return true;
    if (ref.watch(selectedDistrictProvider) != null) return true;
    if (ref.watch(selectedBusinessCategoryProvider) != null) return true;
    if (widget.postType == PostType.event) {
      if (ref.watch(selectedEventDateFilterProvider) != EventDateFilter.all) {
        return true;
      }
      if (ref.watch(selectedEventPriceFilterProvider) != EventPriceFilter.all) {
        return true;
      }
      if (ref.watch(selectedEventTopicFilterProvider) != null) return true;
    } else if (widget.postType == PostType.announcement) {
      if (ref.watch(selectedAnnouncementAudienceFilterProvider) !=
          AnnouncementAudienceFilter.all) {
        return true;
      }
    }
    return false;
  }

  List<FeedPost> _sortPostsIfNearest(
    List<FeedPost> items,
    GeoPoint? userLoc,
    bool sortNearest,
  ) {
    if (!sortNearest || userLoc == null) return items;
    final copy = [...items];
    copy.sort((a, b) {
      final pa = a.coordinates;
      final pb = b.coordinates;
      if (pa == null && pb == null) return 0;
      if (pa == null) return 1;
      if (pb == null) return -1;
      final da = GeoUtils.distanceMeters(userLoc, pa);
      final db = GeoUtils.distanceMeters(userLoc, pb);
      return da.compareTo(db);
    });
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final feedAsync = ref.watch(feedListProvider(widget.postType));
    final savedIds = ref.watch(savedPostIdsProvider).asData?.value ?? <String>{};
    final userLoc = ref.watch(userLocationProvider);
    final sortNearest = ref.watch(sortByNearestProvider);
    final hasFilters = _hasActiveFilters();

    return Column(
      children: [
        const _FeedSearchBar(),
        _FeedFilterBar(postType: widget.postType),
        if (widget.postType == PostType.announcement)
          const _CommunitiesDirectoryBanner(),
        Expanded(
          child: feedAsync.when(
            loading: () => const FeedLoadingSkeleton(),
            error: (_, _) => ErrorStateView(
              onRetry: () => ref.invalidate(feedListProvider(widget.postType)),
            ),
            data: (feedState) {
              if (feedState.items.isEmpty) {
                return RefreshIndicator(
                  onRefresh: () => ref
                      .read(feedListProvider(widget.postType).notifier)
                      .refresh(),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 36),
                      if (hasFilters)
                        EmptyStateView(
                          icon: Icons.filter_alt_off_outlined,
                          title: 'Seçili filtrelere uygun ilan yok',
                          subtitle:
                              'Filtreleri gevşeterek şehirdeki diğer güncel ilanları görebilirsin.',
                          actionLabel: 'Filtreleri Temizle',
                          onAction: _clearTabFilters,
                        )
                      else
                        EmptyStateView(
                          icon: widget.postType.icon,
                          title: AppStrings.emptyFeedTitle,
                          subtitle: AppStrings.emptyFeedSubtitle,
                          actionLabel: AppStrings.emptyFeedBusinessCta,
                          onAction: _onBusinessCta,
                        ),
                    ],
                  ),
                );
              }

              final orderedItems = _sortPostsIfNearest(
                feedState.items,
                userLoc,
                sortNearest,
              );

              return RefreshIndicator(
                onRefresh: () => ref
                    .read(feedListProvider(widget.postType).notifier)
                    .refresh(),
                child: ListView.separated(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                  itemCount:
                      orderedItems.length + (feedState.isLoadingMore ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    if (index >= orderedItems.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final post = orderedItems[index];
                    final coords = post.coordinates;
                    final travel = (userLoc != null && coords != null)
                        ? GeoUtils.estimateTravel(userLoc, coords)
                        : null;
                    return PostCard(
                      post: post,
                      isSaved: savedIds.contains(post.id),
                      travelEstimate: travel,
                      onToggleSave: () => _onToggleSave(post.id),
                      onTap: () => context.push('/post/${post.id}'),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FeedSearchBar extends ConsumerStatefulWidget {
  const _FeedSearchBar();

  @override
  ConsumerState<_FeedSearchBar> createState() => _FeedSearchBarState();
}

class _FeedSearchBarState extends ConsumerState<_FeedSearchBar> {
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      ref.read(feedSearchQueryProvider.notifier).setQuery(value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(feedSearchQueryProvider);
    if (query.isEmpty && _controller.text.isNotEmpty) {
      _controller.clear();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: TextField(
        controller: _controller,
        onChanged: _onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Kampanya, etkinlik, duyuru veya topluluk ara...',
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          suffixIcon: _controller.text.isNotEmpty
              ? IconButton(
                  tooltip: 'Temizle',
                  onPressed: () {
                    _debounce?.cancel();
                    _controller.clear();
                    ref.read(feedSearchQueryProvider.notifier).setQuery('');
                    setState(() {});
                  },
                  icon: const Icon(Icons.close_rounded, size: 18),
                )
              : null,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
        ),
      ),
    );
  }
}

/// Duyurular sekmesinin üstünde şehirdeki kayıtlı topluluklara hızlı erişim kartı.
class _CommunitiesDirectoryBanner extends StatelessWidget {
  const _CommunitiesDirectoryBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Card(
        clipBehavior: Clip.antiAlias,
        color: const Color(0xFFF0F9FF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: const Color(0xFF0E7490).withValues(alpha: 0.28),
          ),
        ),
        child: InkWell(
          onTap: () => context.push('/communities'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0E7490).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.groups_2_outlined,
                    size: 20,
                    color: Color(0xFF0E7490),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kayıtlı Topluluklar & Kulüpler',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0C4A6E),
                        ),
                      ),
                      Text(
                        'Toplulukları incele, tek tıkla katıl veya üyelik talebi gönder',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF0369A1),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF0E7490),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tüm sekmelerde sabit sol "Filtrele" butonu + yanında yalnızca aktif
/// (seçilmiş) filtrelerin tek tıkla silinebilir hapları.
class _FeedFilterBar extends ConsumerWidget {
  const _FeedFilterBar({required this.postType});

  final PostType postType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final selectedDistrict = ref.watch(selectedDistrictProvider);
    final selectedCategory = ref.watch(selectedBusinessCategoryProvider);
    final eventDate = ref.watch(selectedEventDateFilterProvider);
    final eventPrice = ref.watch(selectedEventPriceFilterProvider);
    final eventTopic = ref.watch(selectedEventTopicFilterProvider);
    final announcementAudience =
        ref.watch(selectedAnnouncementAudienceFilterProvider);
    final sortNearest = ref.watch(sortByNearestProvider);

    final activeChips = <Widget>[];

    if (sortNearest) {
      activeChips.add(
        InputChip(
          avatar: const Icon(Icons.near_me_outlined, size: 15),
          label: const Text('Yakınımdakiler'),
          selected: true,
          onDeleted: () =>
              ref.read(sortByNearestProvider.notifier).setEnabled(false),
        ),
      );
    }
    if (postType == PostType.announcement &&
        announcementAudience != AnnouncementAudienceFilter.all) {
      activeChips.add(
        InputChip(
          avatar: Icon(
            announcementAudience == AnnouncementAudienceFilter.membersOnly
                ? Icons.lock_person_outlined
                : Icons.public_rounded,
            size: 15,
          ),
          label: Text(announcementAudience.label),
          selected: true,
          onDeleted: () => ref
              .read(selectedAnnouncementAudienceFilterProvider.notifier)
              .select(AnnouncementAudienceFilter.all),
        ),
      );
    }
    if (postType == PostType.event && eventDate != EventDateFilter.all) {
      activeChips.add(
        InputChip(
          avatar: const Icon(Icons.calendar_today_outlined, size: 14),
          label: Text(eventDate.label),
          selected: true,
          onDeleted: () => ref
              .read(selectedEventDateFilterProvider.notifier)
              .select(EventDateFilter.all),
        ),
      );
    }
    if (postType == PostType.event && eventPrice != EventPriceFilter.all) {
      activeChips.add(
        InputChip(
          label: Text(eventPrice.label),
          selected: true,
          onDeleted: () => ref
              .read(selectedEventPriceFilterProvider.notifier)
              .select(EventPriceFilter.all),
        ),
      );
    }
    if (postType == PostType.event && eventTopic != null) {
      activeChips.add(
        InputChip(
          label: Text(eventTopic.label),
          selected: true,
          onDeleted: () =>
              ref.read(selectedEventTopicFilterProvider.notifier).select(null),
        ),
      );
    }
    if (selectedDistrict != null) {
      activeChips.add(
        InputChip(
          avatar: const Icon(Icons.place_outlined, size: 15),
          label: Text(selectedDistrict),
          selected: true,
          onDeleted: () =>
              ref.read(selectedDistrictProvider.notifier).select(null),
        ),
      );
    }
    if (selectedCategory != null) {
      activeChips.add(
        InputChip(
          label: Text(selectedCategory.label),
          selected: true,
          onDeleted: () =>
              ref.read(selectedBusinessCategoryProvider.notifier).select(null),
        ),
      );
    }

    final activeCount = activeChips.length;

    return SizedBox(
      height: 52,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 8, bottom: 4),
            child: _FilterTriggerButton(
              activeCount: activeCount,
              onTap: () => showFeedFilterSheet(
                context: context,
                postType: postType,
              ),
            ),
          ),
          if (activeChips.isNotEmpty) ...[
            Container(
              width: 1,
              height: 22,
              margin: const EdgeInsets.only(left: 10, top: 4),
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(10, 8, 16, 4),
                scrollDirection: Axis.horizontal,
                itemCount: activeChips.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) => activeChips[index],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterTriggerButton extends StatelessWidget {
  const _FilterTriggerButton({
    required this.activeCount,
    required this.onTap,
  });

  final int activeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isActive = activeCount > 0;

    return Material(
      color: isActive ? theme.colorScheme.primary : Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive
                  ? theme.colorScheme.primary
                  : const Color(0xFFDCD2C8),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.tune_rounded,
                size: 16,
                color: isActive ? Colors.white : theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                'Filtrele',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isActive ? Colors.white : theme.colorScheme.onSurface,
                ),
              ),
              if (isActive) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$activeCount',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
