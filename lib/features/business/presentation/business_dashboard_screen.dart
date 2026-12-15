import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_mode_provider.dart';
import '../../../app/theme.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../feed/presentation/feed_providers.dart';
import '../domain/business_post.dart';
import 'business_providers.dart';
import 'post_editor_screen.dart';

class BusinessDashboardScreen extends ConsumerWidget {
  const BusinessDashboardScreen({
    super.key,
    this.embeddedInShell = false,
  });

  /// Kurumsal alt menü içinde gösterildiğinde ortadaki yuvarlak `+` butonu
  /// yeni ilan eklemeyi üstlendiği için ayrıca FAB gösterilmez.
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
                  'KURUMSAL',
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
            if (embeddedInShell)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: InkWell(
                  onTap: () => ref
                      .read(selectedAppModeProvider.notifier)
                      .switchToIndividual(),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.28),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.swap_horiz_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Bireysel',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              IconButton(
                tooltip: 'Kurumsal Profili Düzenle',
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
                label: const Text('Yeni İlan'),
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
                icon: Icons.storefront_outlined,
                title: 'Onaylı kurumsal hesap gerekli',
                subtitle:
                    'İşletme paneline erişmek için kurumsal başvurunuzun onaylanması gerekir.',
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

                return ResponsiveCenter(
                  child: Column(
                    children: [
                      _DashboardHeaderBar(
                        businessName: business.name,
                        logoUrl: business.logoUrl,
                        activeCount: activePosts.length,
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _PostsListTab(
                              posts: activePosts,
                              isActiveTab: true,
                              onRefresh: () async {
                                ref.invalidate(myBusinessPostsProvider);
                                await ref.read(myBusinessPostsProvider.future);
                              },
                            ),
                            _PostsListTab(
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

class _DashboardHeaderBar extends StatelessWidget {
  const _DashboardHeaderBar({
    required this.businessName,
    required this.logoUrl,
    required this.activeCount,
  });

  final String businessName;
  final String? logoUrl;
  final int activeCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          BusinessAvatar(name: businessName, logoUrl: logoUrl, radius: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              businessName,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          StatusPill(
            label: '$activeCount/5 aktif ilan',
            backgroundColor: activeCount >= 5
                ? const Color(0xFFFFF1E6)
                : theme.colorScheme.primaryContainer,
            foregroundColor: activeCount >= 5
                ? const Color(0xFFB54708)
                : theme.colorScheme.primary,
          ),
        ],
      ),
    );
  }
}

class _PostsListTab extends ConsumerWidget {
  const _PostsListTab({
    required this.posts,
    required this.isActiveTab,
    required this.onRefresh,
  });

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                  ? 'Yayında ilanın yok'
                  : 'Biten veya kapatılan ilan yok',
              subtitle: isActiveTab
                  ? 'Yeni bir kampanya, etkinlik veya iş ilanı yayınlayarak şehrindeki kullanıcılara ulaş.'
                  : 'Süresi dolan veya kapattığın ilanlar burada listelenir.',
              actionLabel: isActiveTab ? 'İlk İlanını Yayınla' : null,
              onAction: isActiveTab ? () => context.push('/post-editor') : null,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
        itemCount: posts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (context, index) {
          final post = posts[index];
          return _DashboardPostCard(
            post: post,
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
    this.onEdit,
    this.onClose,
    this.onDuplicate,
  });

  final BusinessPost post;
  final VoidCallback? onEdit;
  final VoidCallback? onClose;
  final VoidCallback? onDuplicate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppTheme.accentForPostType(post.postType);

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
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusPill(
                  label: post.postType.singularLabel,
                  icon: post.postType.icon,
                  backgroundColor: accent.withValues(alpha: 0.12),
                  foregroundColor: accent,
                ),
                StatusPill(
                  label: statusPill.label,
                  backgroundColor: statusPill.bg,
                  foregroundColor: statusPill.fg,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              post.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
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
                color: theme.colorScheme.surfaceContainerLow,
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

            if (onEdit != null || onClose != null || onDuplicate != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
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
                      label: const Text('Yayından Kaldır'),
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
