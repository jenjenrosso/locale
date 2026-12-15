import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../feed/presentation/feed_providers.dart';
import '../../feed/presentation/widgets/post_card.dart';
import '../../profile/presentation/auth_sheet.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/business.dart';
import '../domain/business_review.dart';
import 'business_providers.dart';
import 'widgets/verified_rating_sheet.dart';

class BusinessProfileScreen extends ConsumerStatefulWidget {
  const BusinessProfileScreen({
    super.key,
    required this.businessId,
    this.checkinToken,
  });

  final String businessId;

  /// QR linki (`?checkin=<token>`) ile açıldığında otomatik doğrulama tetiklenir.
  final String? checkinToken;

  @override
  ConsumerState<BusinessProfileScreen> createState() =>
      _BusinessProfileScreenState();
}

class _BusinessProfileScreenState extends ConsumerState<BusinessProfileScreen> {
  bool _handledCheckinLink = false;

  void _maybeTriggerCheckinFromLink(Business business) {
    final token = widget.checkinToken?.trim();
    if (_handledCheckinLink || token == null || token.isEmpty) return;
    _handledCheckinLink = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      runVerifiedQrCheckin(
        context: context,
        ref: ref,
        business: business,
        qrToken: token,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final businessAsync = ref.watch(businessByIdProvider(widget.businessId));
    final postsAsync =
        ref.watch(businessActivePostsProvider(widget.businessId));
    final ratingAsync =
        ref.watch(businessRatingSummaryProvider(widget.businessId));
    final followedIds =
        ref.watch(followedBusinessIdsProvider).asData?.value ?? <String>{};
    final isFollowing = followedIds.contains(widget.businessId);
    final savedIds = ref.watch(savedPostIdsProvider).asData?.value ?? <String>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Kurumsal Profil')),
      body: businessAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorStateView(
          onRetry: () {
            ref.invalidate(businessByIdProvider(widget.businessId));
            ref.invalidate(businessActivePostsProvider(widget.businessId));
            ref.invalidate(businessRatingSummaryProvider(widget.businessId));
          },
        ),
        data: (business) {
          if (business == null) {
            return const EmptyStateView(
              icon: Icons.store_mall_directory_outlined,
              title: 'Kurum bulunamadı',
              subtitle: 'Bu kurumsal profil artık aktif değil.',
            );
          }

          _maybeTriggerCheckinFromLink(business);

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(businessByIdProvider(widget.businessId));
              ref.invalidate(businessActivePostsProvider(widget.businessId));
              ref.invalidate(businessRatingSummaryProvider(widget.businessId));
            },
            child: ResponsiveCenter(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  _BusinessHeaderCard(
                    business: business,
                    isFollowing: isFollowing,
                    onToggleFollow: () async {
                      if (ref.read(currentAuthUserProvider) == null) {
                        await showAuthSheet(
                          context,
                          message:
                              'Mekânları takip etmek için önce giriş yapmalısın.',
                        );
                        return;
                      }
                      await ref
                          .read(followedBusinessIdsProvider.notifier)
                          .toggle(business.id);
                    },
                  ),
                  const SizedBox(height: 14),
                  _VerifiedRatingSummaryCard(
                    summary:
                        ratingAsync.asData?.value ?? BusinessRatingSummary.empty,
                    onScanQr: () => context.push('/qr-scan'),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Yayındaki İlanlar',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 12),
                  postsAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (_, _) => ErrorStateView(
                      onRetry: () => ref.invalidate(
                        businessActivePostsProvider(widget.businessId),
                      ),
                    ),
                    data: (posts) {
                      if (posts.isEmpty) {
                        return const EmptyStateView(
                          icon: Icons.campaign_outlined,
                          title: 'Aktif ilan bulunmuyor',
                          subtitle:
                              'Bu işletmenin şu anda yayında olan bir kampanya veya etkinliği yok.',
                        );
                      }
                      return Column(
                        children: [
                          for (int i = 0; i < posts.length; i++) ...[
                            if (i > 0) const SizedBox(height: 14),
                            PostCard(
                              post: posts[i],
                              showBusinessRow: false,
                              isSaved: savedIds.contains(posts[i].id),
                              onToggleSave: () async {
                                if (ref.read(currentAuthUserProvider) == null) {
                                  await showAuthSheet(
                                    context,
                                    message: AppStrings.loginRequiredToSave,
                                  );
                                  return;
                                }
                                await ref
                                    .read(savedPostIdsProvider.notifier)
                                    .toggle(posts[i].id);
                              },
                              onTap: () => context.push('/post/${posts[i].id}'),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _VerifiedRatingSummaryCard extends StatelessWidget {
  const _VerifiedRatingSummaryCard({
    required this.summary,
    required this.onScanQr,
  });

  final BusinessRatingSummary summary;
  final VoidCallback onScanQr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topTags = summary.topTags;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCF1DA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    color: Color(0xFFB56E08),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Doğrulanmış Ziyaretçi Puanı',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (summary.isPubliclyVisible)
                        Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 18,
                              color: Color(0xFFE09F1F),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              summary.averageRating.toStringAsFixed(1),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '(${summary.reviewCount} doğrulanmış ziyaret)',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        )
                      else
                        Text(
                          summary.reviewCount == 0
                              ? 'Yalnızca mekânda QR okutan ziyaretçiler puanlayabilir'
                              : 'Puanlama başladı (${summary.reviewCount}/${BusinessRatingSummary.minPublicReviewCount} oy)',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (summary.isPubliclyVisible && topTags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final entry in topTags)
                    StatusPill(
                      label: '${entry.key.label} (${entry.value})',
                      icon: entry.key.icon,
                      backgroundColor: theme.colorScheme.surfaceContainerLow,
                      foregroundColor: theme.colorScheme.onSurface,
                    ),
                ],
              ),
            ],
            if (summary.hasMyReview) ...[
              const SizedBox(height: 10),
              StatusPill(
                label: 'Senin doğrulanmış puanın: ${summary.myRating} ★',
                icon: Icons.check_circle_outline_rounded,
                backgroundColor: const Color(0xFFE7F6EC),
                foregroundColor: const Color(0xFF0F7A43),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: onScanQr,
                style: FilledButton.styleFrom(
                  backgroundColor:
                      AppTheme.brandCrimson.withValues(alpha: 0.10),
                  foregroundColor: AppTheme.brandCrimson,
                  minimumSize: const Size(0, 44),
                ),
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
                label: Text(
                  summary.hasMyReview
                      ? 'QR Okut & Puanını Güncelle'
                      : 'Mekândaysan QR Okut & Puanla',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BusinessHeaderCard extends StatelessWidget {
  const _BusinessHeaderCard({
    required this.business,
    required this.isFollowing,
    required this.onToggleFollow,
  });

  final Business business;
  final bool isFollowing;
  final VoidCallback onToggleFollow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                BusinessAvatar(
                  name: business.name,
                  logoUrl: business.logoUrl,
                  radius: 30,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        business.name,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StatusPill(
                            label: business.categoryEnum.label,
                            icon: business.categoryEnum.icon,
                            backgroundColor: theme.colorScheme.primaryContainer,
                            foregroundColor: theme.colorScheme.primary,
                          ),
                          StatusPill(
                            label: business.district,
                            icon: Icons.place_outlined,
                            backgroundColor:
                                theme.colorScheme.surfaceContainerHighest,
                            foregroundColor: theme.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (business.description.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                business.description,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
            ],
            if (business.address != null && business.address!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      business.address!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                isFollowing
                    ? FilledButton.icon(
                        onPressed: onToggleFollow,
                        icon: const Icon(Icons.notifications_active_rounded,
                            size: 18),
                        label: const Text('Takip Ediliyor'),
                      )
                    : OutlinedButton.icon(
                        onPressed: onToggleFollow,
                        icon: const Icon(Icons.notification_add_outlined,
                            size: 18),
                        label: const Text('Takip Et'),
                      ),
                if (business.whatsappPhone != null &&
                    business.whatsappPhone!.isNotEmpty)
                  FilledButton.tonalIcon(
                    onPressed: () => ExternalLauncher.openWhatsApp(
                      phone: business.whatsappPhone!,
                    ),
                    icon: const Icon(Icons.chat_rounded, size: 18),
                    label: const Text('WhatsApp'),
                  ),
                OutlinedButton.icon(
                  onPressed: () =>
                      ExternalLauncher.openPhoneDialer(business.phone),
                  icon: const Icon(Icons.call_outlined, size: 18),
                  label: const Text('Ara'),
                ),
                if (business.mapsUrl != null && business.mapsUrl!.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () =>
                        ExternalLauncher.openMapsUrl(business.mapsUrl!),
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('Harita'),
                  ),
                if (business.instagramHandle != null &&
                    business.instagramHandle!.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => ExternalLauncher.openInstagram(
                      business.instagramHandle!,
                    ),
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: Text('@${business.instagramHandle}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
