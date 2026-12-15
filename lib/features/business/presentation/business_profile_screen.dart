import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/constants/business_categories.dart';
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
  bool _membershipBusy = false;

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

  Future<void> _onJoinOrRequest(Business business) async {
    if (ref.read(currentAuthUserProvider) == null) {
      await showAuthSheet(
        context,
        message:
            'Topluluğa katılmak ve üyelere özel duyuruları görmek için önce giriş yapmalısın.',
      );
      return;
    }
    if (_membershipBusy) return;
    setState(() => _membershipBusy = true);
    try {
      final resultStatus = await ref
          .read(myCommunityMembershipsProvider.notifier)
          .join(business.id);
      if (!mounted) return;
      final msg = resultStatus == CommunityMembershipStatus.pending
          ? 'Katılım talebin gönderildi! Yönetici onayladığında üyelere özel duyuruları görebileceksin.'
          : '"${business.name}" topluluğuna katıldın! Artık üyelere özel duyurulara da erişebilirsin.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İşlem başarısız: $e')),
      );
    } finally {
      if (mounted) setState(() => _membershipBusy = false);
    }
  }

  Future<void> _onLeaveOrCancel(
    Business business,
    CommunityMembershipStatus currentStatus,
  ) async {
    final isPending = currentStatus == CommunityMembershipStatus.pending;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isPending ? 'Talebi İptal Et' : 'Topluluktan Ayrıl'),
        content: Text(
          isPending
              ? '"${business.name}" için gönderdiğin katılım talebini geri çekmek istiyor musun?'
              : '"${business.name}" topluluğundan ayrılmak istiyor musun? Ayrıldığında üyelere özel duyuruları göremeyeceksin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(isPending ? 'Talebi İptal Et' : 'Ayrıl'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _membershipBusy = true);
    try {
      await ref
          .read(myCommunityMembershipsProvider.notifier)
          .leave(business.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isPending
                ? 'Katılım talebin iptal edildi.'
                : '"${business.name}" topluluğundan ayrıldın.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İşlem başarısız: $e')),
      );
    } finally {
      if (mounted) setState(() => _membershipBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final businessAsync = ref.watch(businessByIdProvider(widget.businessId));
    final postsAsync =
        ref.watch(businessActivePostsProvider(widget.businessId));
    final ratingAsync =
        ref.watch(businessRatingSummaryProvider(widget.businessId));
    final memberCount =
        ref.watch(businessMemberCountProvider(widget.businessId)).asData?.value ??
            0;
    final membersOnlyPostCount = ref
            .watch(businessMembersOnlyPostCountProvider(widget.businessId))
            .asData
            ?.value ??
        0;
    final memberships =
        ref.watch(myCommunityMembershipsProvider).asData?.value ??
            const <String, CommunityMembershipStatus>{};
    final membershipStatus =
        memberships[widget.businessId] ?? CommunityMembershipStatus.none;
    final savedIds = ref.watch(savedPostIdsProvider).asData?.value ?? <String>{};
    final currentUserId = ref.watch(currentAuthUserProvider)?.id;

    return Scaffold(
      appBar: AppBar(title: const Text('Kurumsal Profil')),
      body: businessAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorStateView(
          onRetry: () {
            ref.invalidate(businessByIdProvider(widget.businessId));
            ref.invalidate(businessActivePostsProvider(widget.businessId));
            ref.invalidate(businessRatingSummaryProvider(widget.businessId));
            ref.invalidate(businessMemberCountProvider(widget.businessId));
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

          final isOwner = currentUserId != null &&
              business.ownerUserId == currentUserId;
          final isActiveMember =
              isOwner || membershipStatus == CommunityMembershipStatus.active;

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(businessByIdProvider(widget.businessId));
              ref.invalidate(businessActivePostsProvider(widget.businessId));
              ref.invalidate(businessRatingSummaryProvider(widget.businessId));
              ref.invalidate(businessMemberCountProvider(widget.businessId));
              ref.invalidate(
                businessMembersOnlyPostCountProvider(widget.businessId),
              );
              ref.invalidate(myCommunityMembershipsProvider);
            },
            child: ResponsiveCenter(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  _BusinessHeaderCard(
                    business: business,
                    memberCount: memberCount,
                    membershipStatus: membershipStatus,
                    isOwner: isOwner,
                    membershipBusy: _membershipBusy,
                    onJoin: () => _onJoinOrRequest(business),
                    onLeaveOrCancel: () =>
                        _onLeaveOrCancel(business, membershipStatus),
                  ),
                  const SizedBox(height: 14),
                  _VerifiedRatingSummaryCard(
                    summary:
                        ratingAsync.asData?.value ?? BusinessRatingSummary.empty,
                    onScanQr: () => context.push('/qr-scan'),
                  ),
                  if (!isActiveMember && membersOnlyPostCount > 0) ...[
                    const SizedBox(height: 14),
                    _MembersOnlyTeaserCard(
                      business: business,
                      lockedCount: membersOnlyPostCount,
                      status: membershipStatus,
                      busy: _membershipBusy,
                      onJoin: () => _onJoinOrRequest(business),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Text(
                    'Yayındaki İlanlar & Duyurular',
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
                          title: 'Aktif içerik bulunmuyor',
                          subtitle:
                              'Bu profilin şu anda herkese açık bir kampanya, etkinlik veya duyurusu yok.',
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

class _MembersOnlyTeaserCard extends StatelessWidget {
  const _MembersOnlyTeaserCard({
    required this.business,
    required this.lockedCount,
    required this.status,
    required this.busy,
    required this.onJoin,
  });

  final Business business;
  final int lockedCount;
  final CommunityMembershipStatus status;
  final bool busy;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPending = status == CommunityMembershipStatus.pending;

    return Card(
      color: const Color(0xFFF0F9FF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: AppTheme.announcementAccent.withValues(alpha: 0.35),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.announcementAccent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.lock_person_outlined,
                color: AppTheme.announcementAccent,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$lockedCount üyelere özel duyuru var',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0C4A6E),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isPending
                        ? 'Katılım talebin yönetici onayında. Onaylandığında bu duyurular açılacak.'
                        : business.requiresApprovalToJoin
                            ? 'Katılım talebi gönderip onaylandıktan sonra görebilirsin.'
                            : 'Topluluğa katılarak sadece üyelere açık duyuruları hemen gör.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF0369A1),
                    ),
                  ),
                ],
              ),
            ),
            if (!isPending && status != CommunityMembershipStatus.removed) ...[
              const SizedBox(width: 8),
              FilledButton(
                onPressed: busy ? null : onJoin,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.announcementAccent,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: Text(
                  business.requiresApprovalToJoin ? 'Talep Et' : 'Katıl',
                ),
              ),
            ],
          ],
        ),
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
    required this.memberCount,
    required this.membershipStatus,
    required this.isOwner,
    required this.membershipBusy,
    required this.onJoin,
    required this.onLeaveOrCancel,
  });

  final Business business;
  final int memberCount;
  final CommunityMembershipStatus membershipStatus;
  final bool isOwner;
  final bool membershipBusy;
  final VoidCallback onJoin;
  final VoidCallback onLeaveOrCancel;

  Widget _buildMembershipButton() {
    if (isOwner) {
      return const StatusPill(
        label: 'Yönettiğin Profil',
        icon: Icons.admin_panel_settings_outlined,
        backgroundColor: Color(0xFFE7F6EC),
        foregroundColor: Color(0xFF0F7A43),
      );
    }

    if (membershipBusy) {
      return const FilledButton(
        onPressed: null,
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    switch (membershipStatus) {
      case CommunityMembershipStatus.active:
        return FilledButton.tonalIcon(
          onPressed: onLeaveOrCancel,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFE7F6EC),
            foregroundColor: const Color(0xFF0F7A43),
          ),
          icon: const Icon(Icons.check_circle_rounded, size: 18),
          label: const Text('Üyesin'),
        );
      case CommunityMembershipStatus.pending:
        return OutlinedButton.icon(
          onPressed: onLeaveOrCancel,
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF9A6406),
            side: const BorderSide(color: Color(0xFFE8C170)),
          ),
          icon: const Icon(Icons.hourglass_top_rounded, size: 18),
          label: const Text('Onay Bekliyor'),
        );
      case CommunityMembershipStatus.removed:
        return const OutlinedButton(
          onPressed: null,
          child: Text('Katılım Kısıtlı'),
        );
      case CommunityMembershipStatus.none:
        final joinLabel = business.requiresApprovalToJoin
            ? 'Katılım Talebi Gönder'
            : (business.categoryEnum.isCommunityLike
                ? 'Topluluğa Katıl'
                : 'Üye Ol');
        return FilledButton.icon(
          onPressed: onJoin,
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.announcementAccent,
            foregroundColor: Colors.white,
          ),
          icon: Icon(
            business.requiresApprovalToJoin
                ? Icons.how_to_reg_outlined
                : Icons.group_add_outlined,
            size: 18,
          ),
          label: Text(joinLabel),
        );
    }
  }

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
                          StatusPill(
                            label: '$memberCount üye',
                            icon: Icons.groups_outlined,
                            backgroundColor:
                                theme.colorScheme.surfaceContainerLow,
                            foregroundColor: theme.colorScheme.onSurface,
                          ),
                          if (business.requiresApprovalToJoin)
                            const StatusPill(
                              label: 'Onaylı Katılım',
                              icon: Icons.verified_user_outlined,
                              backgroundColor: Color(0xFFFCF1DA),
                              foregroundColor: Color(0xFF9A6406),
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
                _buildMembershipButton(),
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
