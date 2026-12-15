import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_mode_provider.dart';
import '../../../app/theme.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/constants/business_categories.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/loading_skeleton.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../business/presentation/business_providers.dart';
import '../../cities/presentation/cities_providers.dart';
import '../../profile/presentation/auth_sheet.dart';
import '../../profile/presentation/profile_providers.dart';
import 'feed_providers.dart';
import 'widgets/post_card.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: PostType.values.length, vsync: this);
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
    final selectedDistrict = ref.watch(selectedDistrictProvider);
    final myBusiness = ref.watch(myBusinessProvider).asData?.value;
    final hasApprovedBusiness = myBusiness != null && myBusiness.isApproved;
    final theme = Theme.of(context);

    final cityLabel = selectedCity?.name ??
        (selectedCityId == 'canakkale' ? 'Çanakkale' : (selectedCityId ?? 'Şehir Seç'));
    final districts = selectedCity?.districts ?? const <String>[];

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
            // Yalnızca onaylı kurumsal hesabı olanlarda görünen mod geçiş hapı
            if (hasApprovedBusiness) ...[
              InkWell(
                onTap: () => ref
                    .read(selectedAppModeProvider.notifier)
                    .switchToBusiness(),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.businessSlateDark,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.swap_horiz_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Kurumsal',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            // Şehir seçici hap buton
            InkWell(
              onTap: () => context.push('/select-city?allowBack=1'),
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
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
                    const SizedBox(width: 3),
                    Text(
                      cityLabel,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 1),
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
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(districts.isNotEmpty ? 98 : 48),
          child: Column(
            children: [
              if (districts.isNotEmpty)
                SizedBox(
                  height: 46,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: districts.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final isAll = index == 0;
                      final district = isAll ? null : districts[index - 1];
                      final selected = selectedDistrict == district;
                      return ChoiceChip(
                        label: Text(
                          isAll ? AppStrings.allDistricts : district!,
                        ),
                        selected: selected,
                        onSelected: (_) {
                          ref
                              .read(selectedDistrictProvider.notifier)
                              .select(district);
                        },
                      );
                    },
                  ),
                ),
              TabBar(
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
                  for (final type in PostType.values)
                    Tab(text: type.tabLabel),
                ],
              ),
            ],
          ),
        ),
      ),
      body: ResponsiveCenter(
        child: TabBarView(
          controller: _tabController,
          children: [
            for (final type in PostType.values) _FeedTabBody(postType: type),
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final feedAsync = ref.watch(feedListProvider(widget.postType));
    final savedIds = ref.watch(savedPostIdsProvider).asData?.value ?? <String>{};

    return Column(
      children: [
        if (widget.postType == PostType.event) const _EventQuickFilters(),
        if (widget.postType == PostType.job) const _JobQuickFilters(),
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

              return RefreshIndicator(
                onRefresh: () => ref
                    .read(feedListProvider(widget.postType).notifier)
                    .refresh(),
                child: ListView.separated(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  itemCount:
                      feedState.items.length + (feedState.isLoadingMore ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    if (index >= feedState.items.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final post = feedState.items[index];
                    return PostCard(
                      post: post,
                      isSaved: savedIds.contains(post.id),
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

class _EventQuickFilters extends ConsumerWidget {
  const _EventQuickFilters();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(selectedEventDateFilterProvider);
    return SizedBox(
      height: 46,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
        scrollDirection: Axis.horizontal,
        itemCount: EventDateFilter.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final filter = EventDateFilter.values[index];
          return FilterChip(
            label: Text(filter.label),
            selected: current == filter,
            onSelected: (_) {
              ref.read(selectedEventDateFilterProvider.notifier).select(filter);
            },
          );
        },
      ),
    );
  }
}

class _JobQuickFilters extends ConsumerWidget {
  const _JobQuickFilters();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(selectedWorkTypeFilterProvider);
    final options = <WorkType?>[null, ...WorkType.values];
    return SizedBox(
      height: 46,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final wt = options[index];
          return FilterChip(
            label: Text(wt?.label ?? AppStrings.allDistricts),
            selected: current == wt,
            onSelected: (_) {
              ref.read(selectedWorkTypeFilterProvider.notifier).select(wt);
            },
          );
        },
      ),
    );
  }
}
