import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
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
              onSwitchToList: () => ref
                  .read(discoverViewModeProvider.notifier)
                  .setMode(DiscoverViewMode.list),
            )
          : Stack(
              children: [
                ResponsiveCenter(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      for (final type in _tabs) _FeedTabBody(postType: type),
                    ],
                  ),
                ),
                // Yüzen Harita Modu geçiş butonu (alt orta-üst)
                Positioned(
                  bottom: 18,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: FilledButton.icon(
                      onPressed: () => ref
                          .read(discoverViewModeProvider.notifier)
                          .setMode(DiscoverViewMode.map),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.businessSlateDark,
                        foregroundColor: Colors.white,
                        elevation: 4,
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: const Text('Harita'),
                    ),
                  ),
                ),
              ],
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
    }
  }

  bool _hasActiveFilters() {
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
        _FeedFilterBar(postType: widget.postType),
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
                  // Alt yüzen "Harita" butonu son kartı kapatmasın diye ekstra alt boşluk
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 84),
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

/// Tüm sekmelerde sabit sol "Filtrele" butonu + yatay kaydırılabilir hızlı filtre çipleri,
/// "Yakınımdakiler" konum sıralaması ve aktif filtre rozetleri.
class _FeedFilterBar extends ConsumerWidget {
  const _FeedFilterBar({required this.postType});

  final PostType postType;

  static const _quickCampaignCategories = <BusinessCategory>[
    BusinessCategory.kafe,
    BusinessCategory.restoran,
    BusinessCategory.magaza,
    BusinessCategory.sporSalonu,
  ];

  Future<void> _toggleNearest(BuildContext context, WidgetRef ref) async {
    final currentlyOn = ref.read(sortByNearestProvider);
    if (currentlyOn) {
      ref.read(sortByNearestProvider.notifier).setEnabled(false);
      return;
    }

    if (ref.read(userLocationProvider) != null) {
      ref.read(sortByNearestProvider.notifier).setEnabled(true);
      return;
    }

    final result =
        await ref.read(userLocationProvider.notifier).requestCurrentLocation();
    if (!context.mounted) return;
    if (result == LocationRequestResult.granted) {
      ref.read(sortByNearestProvider.notifier).setEnabled(true);
      return;
    }

    final msg = switch (result) {
      LocationRequestResult.serviceDisabled =>
        'Konum servisi kapalı. Yakındakileri sıralamak için konumu açabilirsin.',
      LocationRequestResult.permissionDenied =>
        'Yakındakileri sıralamak için konum izni gerekli.',
      LocationRequestResult.permissionDeniedForever =>
        'Konum izni kalıcı olarak reddedilmiş. Cihaz ayarlarından açabilirsin.',
      _ => 'Konum alınamadı, lütfen tekrar dene.',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final selectedDistrict = ref.watch(selectedDistrictProvider);
    final selectedCategory = ref.watch(selectedBusinessCategoryProvider);
    final eventDate = ref.watch(selectedEventDateFilterProvider);
    final eventPrice = ref.watch(selectedEventPriceFilterProvider);
    final eventTopic = ref.watch(selectedEventTopicFilterProvider);
    final sortNearest = ref.watch(sortByNearestProvider);

    var activeCount = 0;
    if (selectedDistrict != null) activeCount++;
    if (selectedCategory != null) activeCount++;
    if (postType == PostType.event) {
      if (eventDate != EventDateFilter.all) activeCount++;
      if (eventPrice != EventPriceFilter.all) activeCount++;
      if (eventTopic != null) activeCount++;
    }

    final chips = <Widget>[
      // Konuma göre "Yakınımdakiler" sıralama çipi
      FilterChip(
        avatar: Icon(
          Icons.near_me_outlined,
          size: 16,
          color: sortNearest
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurfaceVariant,
        ),
        label: const Text('Yakınımdakiler'),
        selected: sortNearest,
        onSelected: (_) => _toggleNearest(context, ref),
      ),
    ];

    // 1. Sekmeye özel hızlı filtre çipleri
    if (postType == PostType.event) {
      for (final filter in EventDateFilter.values) {
        chips.add(
          FilterChip(
            label: Text(filter.label),
            selected: eventDate == filter,
            onSelected: (_) =>
                ref.read(selectedEventDateFilterProvider.notifier).select(filter),
          ),
        );
      }
    } else {
      // Kampanyalar sekmesinde hızlı kategori çipleri
      chips.add(
        FilterChip(
          label: const Text(AppStrings.allDistricts),
          selected: selectedCategory == null,
          onSelected: (_) =>
              ref.read(selectedBusinessCategoryProvider.notifier).select(null),
        ),
      );
      for (final cat in _quickCampaignCategories) {
        chips.add(
          FilterChip(
            label: Text(cat.label),
            selected: selectedCategory == cat,
            onSelected: (_) => ref
                .read(selectedBusinessCategoryProvider.notifier)
                .select(selectedCategory == cat ? null : cat),
          ),
        );
      }
    }

    // 2. Modal'dan seçilmiş ek aktif filtreleri tek tıkla silinebilir hap olarak göster
    if (postType == PostType.event && eventPrice != EventPriceFilter.all) {
      chips.add(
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
      chips.add(
        InputChip(
          label: Text(eventTopic.label),
          selected: true,
          onDeleted: () =>
              ref.read(selectedEventTopicFilterProvider.notifier).select(null),
        ),
      );
    }
    if (selectedDistrict != null) {
      chips.add(
        InputChip(
          avatar: const Icon(Icons.place_outlined, size: 15),
          label: Text(selectedDistrict),
          selected: true,
          onDeleted: () =>
              ref.read(selectedDistrictProvider.notifier).select(null),
        ),
      );
    }
    if (selectedCategory != null &&
        !(postType == PostType.campaign &&
            _quickCampaignCategories.contains(selectedCategory))) {
      chips.add(
        InputChip(
          label: Text(selectedCategory.label),
          selected: true,
          onDeleted: () =>
              ref.read(selectedBusinessCategoryProvider.notifier).select(null),
        ),
      );
    }

    return SizedBox(
      height: 52,
      child: Row(
        children: [
          // Sol sabit Filtrele butonu (hiçbir sekmede kaybolmaz)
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
              itemCount: chips.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) => chips[index],
            ),
          ),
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
