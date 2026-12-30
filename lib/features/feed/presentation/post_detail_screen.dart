import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/constants/business_categories.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/utils/geo_utils.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../business/presentation/business_providers.dart';
import '../../profile/presentation/auth_sheet.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/city_poi.dart';
import '../domain/feed_post.dart';
import 'feed_providers.dart';
import 'location_providers.dart';
import 'widgets/report_post_sheet.dart';
import 'widgets/story_share_sheet.dart';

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
    await showStoryShareSheet(
      context: context,
      post: post,
      onStoryShared: () => _trackAction('share'),
      onShareText: () => _shareAsText(post),
    );
  }

  Future<void> _shareAsText(FeedPost post) async {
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
      venue: post.eventLocationName,
      priceText: post.priceText,
      sourceUrl: post.ticketUrl ?? post.sourceUrl,
    );
  }

  Future<void> _onAddToCalendar(FeedPost post) async {
    final start = post.eventStartAt;
    if (start == null) return;
    _trackAction('add_to_calendar');
    final eventUrl = post.ticketUrl ?? post.sourceUrl;
    final rawEnd = post.meta['event_end_at'] as String?;
    final parsedEnd = rawEnd != null ? DateTime.tryParse(rawEnd) : null;
    final loc = post.eventLocationName != null
        ? '${post.eventLocationName}, ${post.cityName}'
        : '${post.district}, ${post.cityName}';
    final details = [
      if (post.priceText != null) 'Giriş: ${post.priceText}',
      if (eventUrl != null) 'Detay: $eventUrl',
      '${AppConfig.appName} üzerinden eklendi.',
    ].join('\n');
    final ok = await ExternalLauncher.addToGoogleCalendar(
      title: post.title,
      startAt: start,
      endAt: parsedEnd,
      location: loc,
      details: details,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Takvim uygulaması açılamadı.')),
      );
    }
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

  Future<void> _openExternalPage(String url, String errorLabel) async {
    final ok = await ExternalLauncher.openInAppBrowser(url);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorLabel)),
      );
    }
  }

  Future<void> _onOpenSourceUrl(FeedPost post) async {
    final url = post.effectiveTicketUrl ?? post.sourceUrl;
    if (url == null) return;
    await _openExternalPage(url, 'İlan sitesi açılamadı.');
  }

  Future<void> _onBuyTicket(FeedPost post) async {
    final url = post.effectiveTicketUrl;
    if (url == null) return;
    await _openExternalPage(url, 'Bilet sayfası açılamadı.');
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
              title: 'Bu paylaşım artık yayında değil',
              subtitle:
                  'Paylaşımın süresi dolmuş veya topluluk yöneticisi tarafından yayından kaldırılmış olabilir.',
              actionLabel: 'Keşfet\'e Dön',
              onAction: () => context.go('/'),
            ),
          );
        }

        final theme = Theme.of(context);
        final accent = AppTheme.accentForPostType(post.postType);
        final hasSourceUrl = post.sourceUrl != null || post.ticketUrl != null;
        final isTicketed = post.isTicketedEvent;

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
              if (post.postType == PostType.event &&
                  post.eventStartAt != null)
                IconButton(
                  onPressed: () => _onAddToCalendar(post),
                  tooltip: 'Takvime Ekle',
                  icon: const Icon(Icons.event_available_outlined),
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
            onOpenSource: hasSourceUrl ? () => _onOpenSourceUrl(post) : null,
            onBuyTicket: isTicketed ? () => _onBuyTicket(post) : null,
            onCall: () => _onCall(post),
            onDirections: post.effectiveMapsUrl != null
                ? () => _onDirections(post)
                : null,
          ),
          body: ResponsiveCenter(
            maxWidth: 760,
            child: ListView(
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
                          if (post.postType == PostType.event &&
                              post.priceText != null)
                            StatusPill(
                              label: post.isFreeEvent
                                  ? 'Ücretsiz'
                                  : (post.priceText ?? 'Ücretli'),
                              backgroundColor: post.isFreeEvent
                                  ? const Color(0xFFE7F6EC)
                                  : const Color(0xFFF3EEFD),
                              foregroundColor: post.isFreeEvent
                                  ? const Color(0xFF0F7A43)
                                  : AppTheme.eventAccent,
                            ),
                          if (post.postType == PostType.announcement)
                            StatusPill(
                              label: post.audienceEnum.label,
                              icon: post.audienceEnum.icon,
                              backgroundColor: post.isMembersOnly
                                  ? const Color(0xFFE0F2FE)
                                  : const Color(0xFFE7F6EC),
                              foregroundColor: post.isMembersOnly
                                  ? const Color(0xFF075985)
                                  : const Color(0xFF0F7A43),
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
                      _PostMetaInfoCard(
                        post: post,
                        onAddToCalendar: () => _onAddToCalendar(post),
                      ),
                      if (post.postType == PostType.event) ...[
                        const SizedBox(height: 14),
                        _EventRsvpCard(postId: post.id),
                      ],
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
                        post.displayDescription,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          height: 1.55,
                        ),
                      ),
                      if (hasSourceUrl) ...[
                        const SizedBox(height: 18),
                        _SourceWebsiteCard(
                          post: post,
                          onOpen: () => _onOpenSourceUrl(post),
                        ),
                      ],
                      const SizedBox(height: 22),
                      Text(
                        'Yayınlayan Topluluk / Düzenleyici',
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
          ),
        );
      },
    );
  }
}

/// Ham URL metni yerine ilan/bilet/kaynak sitesine yönlendiren etkileşimli kart.
class _SourceWebsiteCard extends StatelessWidget {
  const _SourceWebsiteCard({
    required this.post,
    required this.onOpen,
  });

  final FeedPost post;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTicketed = post.isTicketedEvent;
    final accent = AppTheme.accentForPostType(post.postType);
    final sourceLabel = post.sourceName ?? 'Etkinlik Kaynağı';
    final host = isTicketed ? (post.ticketHost ?? post.sourceHost) : post.sourceHost;
    final ctaLabel = isTicketed ? 'Bilet Al' : 'İlan Sitesine Git';

    return Card(
      clipBehavior: Clip.antiAlias,
      color: accent.withValues(alpha: 0.05),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: accent.withValues(alpha: 0.28)),
      ),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isTicketed
                          ? Icons.confirmation_number_rounded
                          : Icons.language_rounded,
                      size: 20,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isTicketed
                              ? 'Bilet Satış: $sourceLabel'
                              : 'Kaynak: $sourceLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (host != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            host,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onOpen,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 44),
                ),
                icon: Icon(
                  isTicketed
                      ? Icons.confirmation_number_rounded
                      : Icons.open_in_new_rounded,
                  size: 18,
                ),
                label: Text(ctaLabel),
              ),
              if (isTicketed) ...[
                const SizedBox(height: 8),
                Text(
                  'Uygulama içi tarayıcıda açılır; cihazındaki Chrome oturumu ve kayıtlı bilgilerinle hızlıca devam edebilirsin.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PostMetaInfoCard extends ConsumerWidget {
  const _PostMetaInfoCard({
    required this.post,
    this.onAddToCalendar,
  });

  final FeedPost post;
  final VoidCallback? onAddToCalendar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userLoc = ref.watch(userLocationProvider);
    final poisBundle = ref.watch(cityPoisProvider).asData?.value;
    final postCoords = post.coordinates;
    final travel = (userLoc != null && postCoords != null)
        ? GeoUtils.estimateTravel(userLoc, postCoords)
        : null;
    final nearestBusStop = (poisBundle != null && postCoords != null)
        ? poisBundle.findNearest(
            origin: postCoords,
            category: PoiCategory.busStop,
            maxStraightMeters: 1500,
          )
        : null;

    final rows = <({
      IconData icon,
      String label,
      String value,
      VoidCallback? onTap,
    })>[];

    if (post.postType == PostType.event && post.eventStartAt != null) {
      rows.add((
        icon: Icons.calendar_month_outlined,
        label: 'Etkinlik Zamanı (Takvime eklemek için dokun)',
        value: DateFormatters.formatFullDateTime(post.eventStartAt!),
        onTap: onAddToCalendar,
      ));
      if (post.eventLocationName != null) {
        rows.add((
          icon: Icons.place_outlined,
          label: 'Yer',
          value: post.eventLocationName!,
          onTap: null,
        ));
      }
      if (post.priceText != null) {
        rows.add((
          icon: Icons.confirmation_number_outlined,
          label: 'Giriş',
          value: post.priceText!,
          onTap: null,
        ));
      }
    }

    if (post.postType == PostType.announcement) {
      rows.add((
        icon: post.audienceEnum.icon,
        label: 'Hedef Kitle',
        value: post.isMembersOnly
            ? 'Sadece Üyelere (${post.businessName} üyeleri)'
            : 'Herkese Açık',
        onTap: null,
      ));
    }

    if (post.postType == PostType.job) {
      if (post.workType != null) {
        rows.add((
          icon: Icons.schedule_outlined,
          label: 'Çalışma Şekli',
          value: post.workType!.label,
          onTap: null,
        ));
      }
      if (post.salaryText != null) {
        rows.add((
          icon: Icons.payments_outlined,
          label: 'Ücret / Koşullar',
          value: post.salaryText!,
          onTap: null,
        ));
      }
    }

    rows.add((
      icon: Icons.location_on_outlined,
      label: 'Konum',
      value: '${post.district}, ${post.cityName}',
      onTap: null,
    ));

    if (travel != null) {
      rows.add((
        icon: Icons.near_me_outlined,
        label: 'Konumuna Uzaklık',
        value:
            '${travel.distanceLabel} • Yürüyerek ~${travel.walkingLabel} • Araçla ~${travel.drivingLabel}',
        onTap: null,
      ));
    }

    if (nearestBusStop != null) {
      rows.add((
        icon: Icons.directions_bus_outlined,
        label: 'En Yakın Otobüs Durağı',
        value:
            '${nearestBusStop.poi.name} (${nearestBusStop.estimate.distanceLabel} • Yürüyerek ~${nearestBusStop.estimate.walkingLabel})',
        onTap: () => ExternalLauncher.openMapsUrl(
          nearestBusStop.poi.googleMapsUrl,
        ),
      ));
    }

    rows.add((
      icon: Icons.timer_outlined,
      label: 'Geçerlilik Bitişi',
      value: DateFormatters.formatDate(post.expiresAt),
      onTap: null,
    ));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            for (int i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(height: 18),
              InkWell(
                onTap: rows[i].onTap,
                borderRadius: BorderRadius.circular(8),
                child: Row(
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
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            rows[i].value,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ),
                    if (rows[i].onTap != null)
                      Icon(
                        Icons.directions_outlined,
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                  ],
                ),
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
    required this.onOpenSource,
    required this.onBuyTicket,
    required this.onCall,
    required this.onDirections,
  });

  final FeedPost post;
  final VoidCallback? onWhatsApp;
  final VoidCallback? onOpenSource;
  final VoidCallback? onBuyTicket;
  final VoidCallback onCall;
  final VoidCallback? onDirections;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppTheme.accentForPostType(post.postType);

    // Ücretli / bilet bağlantılı etkinliklerde her zaman belirgin "Bilet Al"
    // butonu birincil aksiyon olur; WhatsApp'ı olmayan kaynaklı ilanlarda ise
    // "Siteye Git" birincil aksiyon olarak öne çıkarılır.
    final preferTicketPrimary = onBuyTicket != null;
    final preferSourcePrimary =
        !preferTicketPrimary && onWhatsApp == null && onOpenSource != null;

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
              if (preferTicketPrimary || preferSourcePrimary) ...[
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed:
                        preferTicketPrimary ? onBuyTicket : onOpenSource,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                    ),
                    icon: Icon(
                      preferTicketPrimary
                          ? Icons.confirmation_number_rounded
                          : Icons.open_in_new_rounded,
                      size: 18,
                    ),
                    label: Text(
                      preferTicketPrimary ? 'Bilet Al' : 'Siteye Git',
                      overflow: TextOverflow.ellipsis,
                    ),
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
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: onWhatsApp != null
                      ? AppStrings.whatsappCta
                      : AppStrings.callCta,
                  onPressed: onWhatsApp ?? onCall,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: Icon(
                    onWhatsApp != null
                        ? Icons.chat_rounded
                        : Icons.call_outlined,
                    size: 20,
                    color: onWhatsApp != null ? const Color(0xFF15803D) : null,
                  ),
                ),
              ] else ...[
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
            ],
          ),
        ),
      ),
    );
  }
}

/// Etkinlik "Katılıyorum" (RSVP) kartı: canlı katılımcı sayısı ve tek tıkla katılım/iptal.
class _EventRsvpCard extends ConsumerStatefulWidget {
  const _EventRsvpCard({required this.postId});

  final String postId;

  @override
  ConsumerState<_EventRsvpCard> createState() => _EventRsvpCardState();
}

class _EventRsvpCardState extends ConsumerState<_EventRsvpCard> {
  bool _busy = false;

  Future<void> _toggle() async {
    if (ref.read(currentAuthUserProvider) == null) {
      await showAuthSheet(
        context,
        message: 'Etkinliğe katılım bildirmek için önce giriş yapmalısın.',
      );
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(communityMembershipRepositoryProvider)
          .toggleEventRsvp(widget.postId);
      ref.invalidate(eventRsvpSummaryProvider(widget.postId));
      ref.invalidate(eventAttendeesProvider(widget.postId));
      ref.invalidate(myBusinessEventRsvpCountsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.isGoing
                ? 'Harika! Katılımın kaydedildi (${result.count} kişi katılıyor).'
                : 'Katılımın iptal edildi.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İşlem başarısız: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summaryAsync = ref.watch(eventRsvpSummaryProvider(widget.postId));
    final summary = summaryAsync.asData?.value;
    final count = summary?.count ?? 0;
    final isGoing = summary?.isGoing ?? false;
    final theme = Theme.of(context);

    return Card(
      color: isGoing ? const Color(0xFFE7F6EC) : const Color(0xFFF7F4FB),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: (isGoing ? const Color(0xFF0F7A43) : AppTheme.eventAccent)
              .withValues(alpha: 0.3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: (isGoing ? const Color(0xFF0F7A43) : AppTheme.eventAccent)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isGoing ? Icons.event_available_rounded : Icons.how_to_reg_outlined,
                color: isGoing ? const Color(0xFF0F7A43) : AppTheme.eventAccent,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    count > 0 ? '$count kişi katılıyor' : 'İlk katılan sen ol',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: isGoing ? const Color(0xFF0F5132) : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isGoing
                        ? 'Etkinlik katılımın kayıtlı. İptal etmek için tekrar dokun.'
                        : 'Topluluğun kişi sayısını görebilmesi için katılımını bildir.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isGoing
                          ? const Color(0xFF0F7A43)
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _busy ? null : _toggle,
              style: FilledButton.styleFrom(
                backgroundColor:
                    isGoing ? const Color(0xFF0F7A43) : AppTheme.eventAccent,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              icon: _busy
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      isGoing
                          ? Icons.check_circle_rounded
                          : Icons.add_circle_outline_rounded,
                      size: 17,
                    ),
              label: Text(isGoing ? 'Katılıyorum' : 'Katıl'),
            ),
          ],
        ),
      ),
    );
  }
}
