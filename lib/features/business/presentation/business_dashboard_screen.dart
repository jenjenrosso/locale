import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../cities/presentation/cities_providers.dart';
import '../../feed/presentation/feed_providers.dart';
import '../domain/business.dart';
import '../domain/business_post.dart';
import '../domain/event_rsvp.dart';
import 'business_providers.dart';
import 'post_editor_screen.dart';

class BusinessDashboardScreen extends ConsumerWidget {
  const BusinessDashboardScreen({
    super.key,
    this.embeddedInShell = false,
  });

  /// Topluluk alt menüsü içinde gösterildiğinde ortadaki yuvarlak `+` butonu
  /// yeni paylaşım eklemeyi üstlendiği için ayrıca FAB gösterilmez.
  final bool embeddedInShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessAsync = ref.watch(myBusinessProvider);
    final postsAsync = ref.watch(myBusinessPostsProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: Row(
            children: [
              ClipOval(
                child: Image.asset(
                  'assets/icon/locale_logo.png',
                  width: 30,
                  height: 30,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 9),
              const Text(
                'locale',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 19,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.brandCrimson,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'TOPLULUK',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            if (!embeddedInShell)
              IconButton(
                tooltip: 'Topluluk Profilini Düzenle',
                onPressed: () => context.push('/business-apply?edit=1'),
                icon: const Icon(Icons.edit_outlined),
              ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Yayında'),
              Tab(text: 'Biten / Kapatılan'),
            ],
          ),
        ),
        floatingActionButton: embeddedInShell
            ? null
            : FloatingActionButton.extended(
                onPressed: () => context.push('/post-editor'),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Yeni Paylaşım'),
              ),
        body: businessAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => ErrorStateView(
            onRetry: () {
              ref.invalidate(myBusinessProvider);
              ref.invalidate(myBusinessPostsProvider);
            },
          ),
          data: (business) {
            if (business == null || !business.isApproved) {
              return EmptyStateView(
                icon: Icons.groups_2_outlined,
                title: 'Onaylı topluluk hesabı gerekli',
                subtitle:
                    'Topluluk paneline erişmek için başvurunuzun onaylanması gerekir.',
                actionLabel: 'Başvuru Durumuna Git',
                onAction: () => context.pushReplacement('/business-apply'),
              );
            }

            return postsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => ErrorStateView(
                onRetry: () => ref.invalidate(myBusinessPostsProvider),
              ),
              data: (allPosts) {
                final activePosts =
                    allPosts.where((p) => p.isCurrentlyActive).toList();
                final inactivePosts =
                    allPosts.where((p) => !p.isCurrentlyActive).toList();

                final totalViews =
                    allPosts.fold<int>(0, (sum, p) => sum + p.viewCount);
                final totalActions = allPosts.fold<int>(
                  0,
                  (sum, p) => sum + p.totalActionClicks,
                );
                final expiringSoon = activePosts
                    .where(
                      (p) =>
                          p.expiresAt
                              .toUtc()
                              .difference(DateTime.now().toUtc())
                              .inHours <=
                          48,
                    )
                    .toList();

                return ResponsiveCenter(
                  child: Column(
                    children: [
                      _DashboardSummaryStrip(
                        business: business,
                        activeCount: activePosts.length,
                        totalViews: totalViews,
                        totalActions: totalActions,
                      ),
                      if (expiringSoon.isNotEmpty)
                        _ExpiringSoonBanner(
                          count: expiringSoon.length,
                          firstPost: expiringSoon.first,
                        ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _PostsListTab(
                              business: business,
                              posts: activePosts,
                              isActiveTab: true,
                              onRefresh: () async {
                                ref.invalidate(myBusinessPostsProvider);
                                await ref.read(myBusinessPostsProvider.future);
                              },
                            ),
                            _PostsListTab(
                              business: business,
                              posts: inactivePosts,
                              isActiveTab: false,
                              onRefresh: () async {
                                ref.invalidate(myBusinessPostsProvider);
                                await ref.read(myBusinessPostsProvider.future);
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _DashboardSummaryStrip extends StatelessWidget {
  const _DashboardSummaryStrip({
    required this.business,
    required this.activeCount,
    required this.totalViews,
    required this.totalActions,
  });

  final Business business;
  final int activeCount;
  final int totalViews;
  final int totalActions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rate = totalViews > 0 ? (totalActions / totalViews * 100) : 0.0;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              BusinessAvatar(
                name: business.name,
                logoUrl: business.logoUrl,
                radius: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      business.name,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${business.district} • ${business.categoryEnum.label}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: '$activeCount/5 aktif',
                backgroundColor: activeCount >= 5
                    ? const Color(0xFFFFF1E6)
                    : theme.colorScheme.primaryContainer,
                foregroundColor: activeCount >= 5
                    ? const Color(0xFFB54708)
                    : theme.colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.businessSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _MiniKpi(
                    label: 'Toplam Görünme',
                    value: '$totalViews',
                  ),
                ),
                Container(width: 1, height: 24, color: const Color(0xFFD9DFE7)),
                Expanded(
                  child: _MiniKpi(
                    label: 'Toplam İletişim',
                    value: '$totalActions',
                  ),
                ),
                Container(width: 1, height: 24, color: const Color(0xFFD9DFE7)),
                Expanded(
                  child: _MiniKpi(
                    label: 'Dönüşüm',
                    value: '%${rate.toStringAsFixed(1)}',
                    highlight: rate >= 8.0,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniKpi extends StatelessWidget {
  const _MiniKpi({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: highlight
                ? const Color(0xFF0F7A43)
                : theme.colorScheme.onSurface,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10.5,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ExpiringSoonBanner extends StatelessWidget {
  const _ExpiringSoonBanner({
    required this.count,
    required this.firstPost,
  });

  final int count;
  final BusinessPost firstPost;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFF4E5),
      child: InkWell(
        onTap: () => context.push(
          '/post-editor',
          extra: PostEditorArgs(editPost: firstPost),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            children: [
              const Icon(
                Icons.timer_outlined,
                size: 18,
                color: Color(0xFFB54708),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  count == 1
                      ? '"${firstPost.title}" ilanın 48 saat içinde bitiyor.'
                      : '$count ilanın 48 saat içinde sona eriyor.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF93370D),
                  ),
                ),
              ),
              const Text(
                'Düzenle',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFB54708),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PostsListTab extends ConsumerWidget {
  const _PostsListTab({
    required this.business,
    required this.posts,
    required this.isActiveTab,
    required this.onRefresh,
  });

  final Business business;
  final List<BusinessPost> posts;
  final bool isActiveTab;
  final Future<void> Function() onRefresh;

  Future<void> _confirmClosePost(
    BuildContext context,
    WidgetRef ref,
    BusinessPost post,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İlanı yayından kaldır?'),
        content: Text(
          '"${post.title}" ilanı hemen yayından kaldırılacak. İstediğin zaman kopyalayıp yeniden yayınlayabilirsin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Yayından Kaldır'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    try {
      await ref.read(businessRepositoryProvider).closePost(post.id);
      ref.invalidate(myBusinessPostsProvider);
      ref.invalidate(feedListProvider(post.postType));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İlan yayından kaldırıldı.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İşlem başarısız: $e')),
      );
    }
  }

  void _showAttendeesSheet(BuildContext context, BusinessPost post) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EventAttendeesSheet(post: post),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedCity = ref.watch(selectedCityProvider);
    final rsvpCounts =
        ref.watch(myBusinessEventRsvpCountsProvider).asData?.value ??
            const <String, int>{};
    if (posts.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 40),
            EmptyStateView(
              icon: isActiveTab
                  ? Icons.campaign_outlined
                  : Icons.history_rounded,
              title: isActiveTab
                  ? 'Yayında paylaşımın yok'
                  : 'Biten veya kapatılan paylaşım yok',
              subtitle: isActiveTab
                  ? 'Ortadaki + butonuna dokunarak yeni bir etkinlik veya topluluk duyurusu yayınla.'
                  : 'Süresi dolan veya kapattığın paylaşımlar burada listelenir.',
              actionLabel: isActiveTab ? 'İlk Paylaşımını Yayınla' : null,
              onAction: isActiveTab ? () => context.push('/post-editor') : null,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(myBusinessEventRsvpCountsProvider);
        await onRefresh();
      },
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        itemCount: posts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (context, index) {
          final post = posts[index];
          final rsvpCount = rsvpCounts[post.id] ?? 0;
          return _DashboardPostCard(
            post: post,
            rsvpCount: rsvpCount,
            onShowAttendees: post.type == 'event'
                ? () => _showAttendeesSheet(context, post)
                : null,
            onPreview: post.isCurrentlyActive
                ? () => context.push('/post/${post.id}')
                : null,
            onShare: post.isCurrentlyActive
                ? () => ExternalLauncher.sharePost(
                      title: post.title,
                      businessName: business.name,
                      cityName: selectedCity?.id == post.cityId
                          ? selectedCity!.name
                          : post.cityId,
                      district: post.district,
                    )
                : null,
            onEdit: post.isCurrentlyActive
                ? () => context.push(
                      '/post-editor',
                      extra: PostEditorArgs(editPost: post),
                    )
                : null,
            onClose: post.isCurrentlyActive
                ? () => _confirmClosePost(context, ref, post)
                : null,
            onDuplicate: !post.isRemoved
                ? () => context.push(
                      '/post-editor',
                      extra: PostEditorArgs(duplicateFrom: post),
                    )
                : null,
          );
        },
      ),
    );
  }
}

class _DashboardPostCard extends StatelessWidget {
  const _DashboardPostCard({
    required this.post,
    this.rsvpCount = 0,
    this.onShowAttendees,
    this.onPreview,
    this.onShare,
    this.onEdit,
    this.onClose,
    this.onDuplicate,
  });

  final BusinessPost post;
  final int rsvpCount;
  final VoidCallback? onShowAttendees;
  final VoidCallback? onPreview;
  final VoidCallback? onShare;
  final VoidCallback? onEdit;
  final VoidCallback? onClose;
  final VoidCallback? onDuplicate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppTheme.accentForPostType(post.postType);
    final ctr = post.viewCount > 0
        ? (post.totalActionClicks / post.viewCount * 100)
        : 0.0;

    final ({String label, Color bg, Color fg}) statusPill;
    if (post.isRemoved) {
      statusPill = (
        label: 'Topluluk kuralları nedeniyle kaldırıldı',
        bg: theme.colorScheme.errorContainer,
        fg: theme.colorScheme.onErrorContainer,
      );
    } else if (post.isClosed) {
      statusPill = (
        label: 'Kapatıldı',
        bg: theme.colorScheme.surfaceContainerHighest,
        fg: theme.colorScheme.onSurfaceVariant,
      );
    } else if (post.isExpired) {
      statusPill = (
        label: 'Süresi Doldu',
        bg: theme.colorScheme.surfaceContainerHighest,
        fg: theme.colorScheme.onSurfaceVariant,
      );
    } else {
      statusPill = (
        label: DateFormatters.formatRemaining(post.expiresAt),
        bg: const Color(0xFFE7F6EC),
        fg: const Color(0xFF0F7A43),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusPill(
                        label: post.postType.singularLabel,
                        icon: post.postType.icon,
                        backgroundColor: accent.withValues(alpha: 0.12),
                        foregroundColor: accent,
                      ),
                      if (post.isMembersOnly)
                        const StatusPill(
                          label: 'Sadece Üyelere',
                          icon: Icons.lock_person_outlined,
                          backgroundColor: Color(0xFFE0F2FE),
                          foregroundColor: Color(0xFF075985),
                        ),
                      if (post.type == 'event')
                        StatusPill(
                          label: '$rsvpCount katılımcı',
                          icon: Icons.how_to_reg_outlined,
                          backgroundColor: const Color(0xFFE7F6EC),
                          foregroundColor: const Color(0xFF0F7A43),
                        ),
                      StatusPill(
                        label: statusPill.label,
                        backgroundColor: statusPill.bg,
                        foregroundColor: statusPill.fg,
                      ),
                    ],
                  ),
                ),
                if (post.viewCount > 0)
                  StatusPill(
                    label: '%${ctr.toStringAsFixed(0)} etkileşim',
                    backgroundColor: const Color(0xFFEFF3F8),
                    foregroundColor: AppTheme.businessSlateDark,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              post.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${post.district} • Bitiş: ${DateFormatters.formatDate(post.expiresAt)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),

            // İstatistik çubuğu
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.businessSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _MetricItem(
                    icon: Icons.visibility_outlined,
                    value: post.viewCount,
                    label: 'Görünme',
                  ),
                  _MetricItem(
                    icon: Icons.chat_outlined,
                    value: post.whatsappClickCount,
                    label: 'WhatsApp',
                  ),
                  _MetricItem(
                    icon: Icons.call_outlined,
                    value: post.callClickCount,
                    label: 'Arama',
                  ),
                  _MetricItem(
                    icon: Icons.directions_outlined,
                    value: post.directionsClickCount,
                    label: 'Tarif',
                  ),
                  _MetricItem(
                    icon: Icons.share_outlined,
                    value: post.shareCount,
                    label: 'Paylaşım',
                  ),
                ],
              ),
            ),

            if (onShowAttendees != null ||
                onPreview != null ||
                onShare != null ||
                onEdit != null ||
                onClose != null ||
                onDuplicate != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onShowAttendees != null)
                    FilledButton.tonalIcon(
                      onPressed: onShowAttendees,
                      icon: const Icon(Icons.groups_2_outlined, size: 16),
                      label: Text('Katılımcılar ($rsvpCount)'),
                    ),
                  if (onPreview != null)
                    OutlinedButton.icon(
                      onPressed: onPreview,
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('Önizle'),
                    ),
                  if (onShare != null)
                    OutlinedButton.icon(
                      onPressed: onShare,
                      icon: const Icon(Icons.share_outlined, size: 16),
                      label: const Text('Paylaş'),
                    ),
                  if (onEdit != null)
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Düzenle'),
                    ),
                  if (onClose != null)
                    OutlinedButton.icon(
                      onPressed: onClose,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                      ),
                      icon: const Icon(Icons.unpublished_outlined, size: 16),
                      label: const Text('Kaldır'),
                    ),
                  if (onDuplicate != null && !post.isCurrentlyActive)
                    FilledButton.tonalIcon(
                      onPressed: onDuplicate,
                      icon: const Icon(Icons.copy_all_rounded, size: 16),
                      label: const Text('Kopyala ve Yeniden Yayınla'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EventAttendeesSheet extends ConsumerWidget {
  const _EventAttendeesSheet({required this.post});

  final BusinessPost post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendeesAsync = ref.watch(eventAttendeesProvider(post.id));
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
            child: Row(
              children: [
                const Icon(
                  Icons.event_available_rounded,
                  color: Color(0xFF0F7A43),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${post.title} — Katılımcılar',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Yenile',
                  onPressed: () {
                    ref.invalidate(eventAttendeesProvider(post.id));
                    ref.invalidate(myBusinessEventRsvpCountsProvider);
                  },
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: attendeesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Katılımcı listesi yüklenemedi: $e'),
              ),
              data: (attendees) {
                if (attendees.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.groups_2_outlined,
                          size: 42,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Henüz katılımcı yok',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Kullanıcılar etkinlik detayından "Katıl" butonuna bastığında burada listelenir.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: attendees.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final EventAttendee att = attendees[index];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFE7F6EC),
                        child: Text(
                          att.fullName.characters.first.toUpperCase(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F7A43),
                          ),
                        ),
                      ),
                      title: Text(
                        att.fullName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        [
                          if (att.email != null && att.email!.isNotEmpty)
                            att.email!,
                          DateFormatters.formatFullDateTime(att.rsvpAt),
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricItem extends StatelessWidget {
  const _MetricItem({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.primary),
        const SizedBox(height: 3),
        Text(
          '$value',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
