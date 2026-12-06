import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/constants/business_categories.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../profile/presentation/auth_sheet.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/feed_post.dart';
import 'feed_providers.dart';
import 'widgets/report_post_sheet.dart';

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.postId});

  final String postId;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recordViewOnce();
    });
  }

  Future<void> _recordViewOnce() async {
    final isFirst =
        ref.read(viewedPostsProvider.notifier).markViewedIfFirst(widget.postId);
    if (!isFirst) return;
    try {
      await ref.read(feedRepositoryProvider).incrementView(widget.postId);
    } catch (_) {
      // Sayaç hatası kullanıcı deneyimini kesintiye uğratmaz.
    }
  }

  Future<void> _trackAction(String action) async {
    try {
      await ref
          .read(feedRepositoryProvider)
          .incrementAction(widget.postId, action);
    } catch (_) {
      // Sessiz devam.
    }
  }

  Future<void> _onToggleSave(String postId) async {
    if (ref.read(currentAuthUserProvider) == null) {
      await showAuthSheet(context, message: AppStrings.loginRequiredToSave);
      return;
    }
    try {
      await ref.read(savedPostIdsProvider.notifier).toggle(postId);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İşlem başarısız: $e')),
      );
    }
  }

  Future<void> _onShare(FeedPost post) async {
    _trackAction('share');
    final highlight = switch (post.postType) {
      PostType.event when post.eventStartAt != null =>
        DateFormatters.formatFullDateTime(post.eventStartAt!),
      PostType.job => post.workType?.label,
      _ => post.discountBadge,
    };
    await ExternalLauncher.sharePost(
      title: post.title,
      businessName: post.businessName,
      cityName: post.cityName,
      district: post.district,
      highlightLine: highlight,
    );
  }

  Future<void> _onWhatsApp(FeedPost post) async {
    final phone = post.businessWhatsappPhone;
    if (phone == null || phone.isEmpty) return;
    _trackAction('whatsapp');
    final ok = await ExternalLauncher.openWhatsApp(
      phone: phone,
      prefilledMessage:
          'Merhaba, ${AppConfig.appName}\'deki "${post.title}" ilanınız için yazıyorum.',
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp açılamadı.')),
      );
    }
  }

  Future<void> _onCall(FeedPost post) async {
    _trackAction('call');
    final ok = await ExternalLauncher.openPhoneDialer(post.businessPhone);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Telefon uygulaması açılamadı.')),
      );
    }
  }

  Future<void> _onDirections(FeedPost post) async {
    final url = post.effectiveMapsUrl;
    if (url == null) return;
    _trackAction('directions');
    final ok = await ExternalLauncher.openMapsUrl(url);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harita uygulaması açılamadı.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final postAsync = ref.watch(postDetailProvider(widget.postId));
    final savedIds = ref.watch(savedPostIdsProvider).asData?.value ?? <String>{};
    final isSaved = savedIds.contains(widget.postId);

    return postAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorStateView(
          onRetry: () => ref.invalidate(postDetailProvider(widget.postId)),
        ),
      ),
      data: (post) {
        if (post == null) {
          return Scaffold(
            appBar: AppBar(),
            body: EmptyStateView(
              icon: Icons.event_busy_rounded,
              title: 'Bu ilan artık yayında değil',
              subtitle:
                  'İlanın süresi dolmuş veya işletme tarafından yayından kaldırılmış olabilir.',
              actionLabel: 'Keşfet\'e Dön',
              onAction: () => context.go('/'),
            ),
          );
        }

        final theme = Theme.of(context);
        final accent = AppTheme.accentForPostType(post.postType);

        return Scaffold(
          appBar: AppBar(
            title: Text(post.postType.singularLabel),
            actions: [
              IconButton(
                onPressed: () => _onToggleSave(post.id),
                tooltip: isSaved ? AppStrings.savedAction : AppStrings.saveAction,
                icon: Icon(
                  isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: isSaved ? theme.colorScheme.primary : null,
                ),
              ),
              IconButton(
                onPressed: () => _onShare(post),
                tooltip: AppStrings.shareCta,
                icon: const Icon(Icons.share_outlined),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'report') {
                    showReportPostSheet(
                      context: context,
                      postId: post.id,
                      postTitle: post.title,
                    );
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'report',
                    child: Row(
                      children: [
                        Icon(Icons.flag_outlined, size: 20),
                        SizedBox(width: 10),
                        Text(AppStrings.reportCta),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          bottomNavigationBar: _BottomActionBar(
            post: post,
            onWhatsApp: post.businessWhatsappPhone != null
                ? () => _onWhatsApp(post)
                : null,
            onCall: () => _onCall(post),
            onDirections: post.effectiveMapsUrl != null
                ? () => _onDirections(post)
                : null,
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (post.imageUrl != null && post.imageUrl!.isNotEmpty)
                AspectRatio(
                  aspectRatio: 16 / 10,
                  child: CachedNetworkImage(
                    imageUrl: post.imageUrl!,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => Container(
                      color: accent.withValues(alpha: 0.08),
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                    errorWidget: (_, _, _) => Container(
                      color: accent.withValues(alpha: 0.08),
                      child: Icon(
                        post.postType.icon,
                        size: 48,
                        color: accent.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        StatusPill(
                          label: post.postType.singularLabel,
                          icon: post.postType.icon,
                          backgroundColor: accent.withValues(alpha: 0.12),
                          foregroundColor: accent,
                        ),
                        if (post.discountBadge != null)
                          StatusPill(
                            label: post.discountBadge!,
                            backgroundColor: const Color(0xFFFFF1E6),
                            foregroundColor: const Color(0xFFB54708),
                          ),
                        if (post.workType != null)
                          StatusPill(
                            label: post.workType!.label,
                            backgroundColor: const Color(0xFFE7F6EC),
                            foregroundColor: const Color(0xFF0F7A43),
                          ),
                        StatusPill(
                          label: DateFormatters.formatRemaining(post.expiresAt),
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHighest,
                          foregroundColor: theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      post.title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _PostMetaInfoCard(post: post),
                    const SizedBox(height: 18),
                    Text(
                      'Detaylar',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      post.description,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Yayınlayan Kurum / İşletme',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        leading: BusinessAvatar(
                          name: post.businessName,
                          logoUrl: post.businessLogoUrl,
                          radius: 22,
                        ),
                        title: Text(
                          post.businessName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${post.categoryEnum.label} • ${post.businessDistrict}, ${post.cityName}',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () =>
                            context.push('/business/${post.businessId}'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PostMetaInfoCard extends StatelessWidget {
  const _PostMetaInfoCard({required this.post});

  final FeedPost post;

  @override
  Widget build(BuildContext context) {
    final rows = <({IconData icon, String label, String value})>[];

    if (post.postType == PostType.event && post.eventStartAt != null) {
      rows.add((
        icon: Icons.calendar_month_outlined,
        label: 'Etkinlik Zamanı',
        value: DateFormatters.formatFullDateTime(post.eventStartAt!),
      ));
      if (post.eventLocationName != null) {
        rows.add((
          icon: Icons.place_outlined,
          label: 'Yer',
          value: post.eventLocationName!,
        ));
      }
      if (post.priceText != null) {
        rows.add((
          icon: Icons.confirmation_number_outlined,
          label: 'Giriş',
          value: post.priceText!,
        ));
      }
    }

    if (post.postType == PostType.job) {
      if (post.workType != null) {
        rows.add((
          icon: Icons.schedule_outlined,
          label: 'Çalışma Şekli',
          value: post.workType!.label,
        ));
      }
      if (post.salaryText != null) {
        rows.add((
          icon: Icons.payments_outlined,
          label: 'Ücret / Koşullar',
          value: post.salaryText!,
        ));
      }
    }

    rows.add((
      icon: Icons.location_on_outlined,
      label: 'Konum',
      value: '${post.district}, ${post.cityName}',
    ));

    rows.add((
      icon: Icons.timer_outlined,
      label: 'Geçerlilik Bitişi',
      value: DateFormatters.formatDate(post.expiresAt),
    ));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            for (int i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    rows[i].icon,
                    size: 20,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rows[i].label,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          rows[i].value,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ],
                    ),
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

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({
    required this.post,
    required this.onWhatsApp,
    required this.onCall,
    required this.onDirections,
  });

  final FeedPost post;
  final VoidCallback? onWhatsApp;
  final VoidCallback onCall;
  final VoidCallback? onDirections;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              if (onWhatsApp != null) ...[
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: onWhatsApp,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.chat_rounded, size: 18),
                    label: const Text(AppStrings.whatsappCta),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: onWhatsApp == null
                    ? FilledButton.icon(
                        onPressed: onCall,
                        icon: const Icon(Icons.call_rounded, size: 18),
                        label: const Text(AppStrings.callCta),
                      )
                    : OutlinedButton.icon(
                        onPressed: onCall,
                        icon: const Icon(Icons.call_outlined, size: 18),
                        label: const Text(AppStrings.callCta),
                      ),
              ),
              if (onDirections != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onDirections,
                    icon: const Icon(Icons.directions_outlined, size: 18),
                    label: const Text(
                      'Tarif',
                      overflow: TextOverflow.ellipsis,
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
