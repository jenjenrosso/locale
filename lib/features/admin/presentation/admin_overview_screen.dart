import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../domain/admin_overview_metrics.dart';
import 'admin_providers.dart';

/// Locale Yönetici (3. Arayüz) — Canlı Sistem Özeti ve Analitik Ekranı.
class AdminOverviewScreen extends ConsumerWidget {
  const AdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metricsAsync = ref.watch(adminOverviewProvider);

    return Scaffold(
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
                color: AppTheme.adminGold,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'YÖNETİCİ',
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
          IconButton(
            tooltip: 'Verileri Yenile',
            onPressed: () {
              ref.invalidate(adminOverviewProvider);
              ref.invalidate(pendingBusinessesProvider);
              ref.invalidate(openReportsProvider);
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: metricsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorStateView(
          onRetry: () => ref.invalidate(adminOverviewProvider),
        ),
        data: (metrics) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminOverviewProvider);
            ref.invalidate(pendingBusinessesProvider);
            ref.invalidate(openReportsProvider);
            await ref.read(adminOverviewProvider.future);
          },
          child: ResponsiveCenter(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
              children: [
                if (metrics.totalModerationQueue > 0) ...[
                  _ModerationAlertBanner(
                    pendingCount: metrics.pendingBusinessesCount,
                    reportsCount: metrics.openReportsCount,
                    onTap: () => context.go('/admin/moderation'),
                  ),
                  const SizedBox(height: 16),
                ],
                _SectionHeader(
                  title: 'Canlı Platform Özeti',
                  subtitle: 'Türkiye geneli 81 il ve toplulukların anlık durumu',
                ),
                const SizedBox(height: 10),
                _KpiGrid(
                  metrics: metrics,
                  onTapModeration: () => context.go('/admin/moderation'),
                  onTapContent: () => context.go('/admin/content'),
                ),
                const SizedBox(height: 18),
                _AutomationStatusCard(
                  autoSyncedActiveCount: metrics.autoSyncedActiveEventsCount,
                  lastSyncAt: metrics.lastAutoSyncAt,
                ),
                const SizedBox(height: 18),
                _CategoryDistributionCard(metrics: metrics),
                const SizedBox(height: 18),
                _ChannelEngagementCard(metrics: metrics),
                if (metrics.activePostsByDistrict.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _DistrictCoverageCard(
                    districtCounts: metrics.activePostsByDistrict,
                    totalActive: metrics.activePostsCount,
                  ),
                ],
                if (metrics.topActivePosts.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _TopPostsCard(posts: metrics.topActivePosts),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _ModerationAlertBanner extends StatelessWidget {
  const _ModerationAlertBanner({
    required this.pendingCount,
    required this.reportsCount,
    required this.onTap,
  });

  final int pendingCount;
  final int reportsCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[];
    if (pendingCount > 0) parts.add('$pendingCount kurumsal başvuru');
    if (reportsCount > 0) parts.add('$reportsCount açık şikayet');

    return Card(
      color: const Color(0xFFFFF8EB),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFF3C66E)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.adminGold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.notifications_active_outlined,
                  color: Color(0xFF9A6406),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'İnceleme Bekleyen İşlem Var',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF6E4704),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${parts.join(' ve ')} onayını bekliyor.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF8A5A0A),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF9A6406),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({
    required this.metrics,
    required this.onTapModeration,
    required this.onTapContent,
  });

  final AdminOverviewMetrics metrics;
  final VoidCallback onTapModeration;
  final VoidCallback onTapContent;

  @override
  Widget build(BuildContext context) {
    final conversionStr = metrics.conversionRatePercent.toStringAsFixed(1);
    final cards = [
      _KpiTileData(
        icon: Icons.bolt_rounded,
        iconBg: const Color(0xFFE3E7FA),
        iconFg: const Color(0xFF28357A),
        value: '${metrics.activePostsCount}',
        label: 'Aktif Paylaşım',
        subtext:
            '${metrics.activeEventCount} etkinlik · ${metrics.activeAnnouncementCount} duyuru',
        onTap: onTapContent,
      ),
      _KpiTileData(
        icon: Icons.visibility_outlined,
        iconBg: const Color(0xFFE7F5EE),
        iconFg: AppTheme.jobAccent,
        value: '${metrics.totalViews}',
        label: 'Toplam Görüntülenme',
        subtext: 'Dönüşüm oranı %$conversionStr',
      ),
      _KpiTileData(
        icon: Icons.touch_app_outlined,
        iconBg: const Color(0xFFFDEDE6),
        iconFg: AppTheme.campaignAccent,
        value: '${metrics.totalActions}',
        label: 'Toplam Etkileşim',
        subtext: 'WA, arama, yol, paylaşım',
      ),
      _KpiTileData(
        icon: Icons.groups_2_outlined,
        iconBg: const Color(0xFFF0ECFA),
        iconFg: AppTheme.eventAccent,
        value: '${metrics.approvedBusinessesCount}',
        label: 'Onaylı Topluluk',
        subtext:
            '${metrics.ownedApprovedBusinessesCount} sahipli · ${metrics.ghostApprovedBusinessesCount} rehber',
        onTap: onTapContent,
      ),
      _KpiTileData(
        icon: Icons.people_outline_rounded,
        iconBg: const Color(0xFFE8F1FB),
        iconFg: const Color(0xFF1D5D9B),
        value: '${metrics.registeredUsersCount}',
        label: 'Kayıtlı Hesap',
        subtext: 'Uygulamaya üye kullanıcılar',
      ),
      _KpiTileData(
        icon: Icons.shield_outlined,
        iconBg: metrics.totalModerationQueue > 0
            ? const Color(0xFFFCF1DA)
            : const Color(0xFFE7F5EE),
        iconFg: metrics.totalModerationQueue > 0
            ? const Color(0xFF9A6406)
            : AppTheme.jobAccent,
        value: '${metrics.totalModerationQueue}',
        label: 'Moderasyon Kuyruğu',
        subtext:
            '${metrics.pendingBusinessesCount} başvuru · ${metrics.openReportsCount} şikayet',
        onTap: onTapModeration,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 600 ? 3 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cards.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: crossAxisCount == 3 ? 1.45 : 1.32,
          ),
          itemBuilder: (context, index) => _KpiTile(data: cards[index]),
        );
      },
    );
  }
}

class _KpiTileData {
  const _KpiTileData({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.value,
    required this.label,
    required this.subtext,
    this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String value;
  final String label;
  final String subtext;
  final VoidCallback? onTap;
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({required this.data});

  final _KpiTileData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: data.onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: data.iconBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(data.icon, size: 18, color: data.iconFg),
                  ),
                  const Spacer(),
                  if (data.onTap != null)
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                ],
              ),
              const Spacer(),
              Text(
                data.value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                data.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                data.subtext,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AutomationStatusCard extends StatelessWidget {
  const _AutomationStatusCard({
    required this.autoSyncedActiveCount,
    required this.lastSyncAt,
  });

  final int autoSyncedActiveCount;
  final DateTime? lastSyncAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLive = autoSyncedActiveCount > 0;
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
                    color: isLive
                        ? const Color(0xFFE7F5EE)
                        : theme.colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.sync_rounded,
                    color: isLive
                        ? AppTheme.jobAccent
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Etkinlik Otomasyonu (GitHub Actions)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Her gün 09:00 (TR) otomatik tarama aktif',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: isLive ? 'Aktif' : 'Bekliyor',
                  backgroundColor: isLive
                      ? const Color(0xFFE7F5EE)
                      : const Color(0xFFFCF1DA),
                  foregroundColor: isLive
                      ? AppTheme.jobAccent
                      : const Color(0xFF9A6406),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.adminSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$autoSyncedActiveCount otomatik etkinlik yayında',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          lastSyncAt != null
                              ? 'Son veri aktarımı: ${DateFormatters.formatFullDateTime(lastSyncAt!)}'
                              : 'Henüz otomatik kayıt bulunmuyor.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryDistributionCard extends StatelessWidget {
  const _CategoryDistributionCard({required this.metrics});

  final AdminOverviewMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = metrics.activePostsCount;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Aktif İçerik Dağılımı',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            if (total > 0)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 12,
                  child: Row(
                    children: [
                      if (metrics.activeCampaignCount > 0)
                        Expanded(
                          flex: metrics.activeCampaignCount,
                          child: Container(color: AppTheme.campaignAccent),
                        ),
                      if (metrics.activeEventCount > 0)
                        Expanded(
                          flex: metrics.activeEventCount,
                          child: Container(color: AppTheme.eventAccent),
                        ),
                      if (metrics.activeAnnouncementCount > 0)
                        Expanded(
                          flex: metrics.activeAnnouncementCount,
                          child: Container(color: AppTheme.announcementAccent),
                        ),
                      if (metrics.activeJobCount > 0)
                        Expanded(
                          flex: metrics.activeJobCount,
                          child: Container(color: AppTheme.jobAccent),
                        ),
                    ],
                  ),
                ),
              )
            else
              Container(
                height: 12,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                if (metrics.activeCampaignCount > 0)
                  _LegendDot(
                    color: AppTheme.campaignAccent,
                    label: 'Kampanya (${metrics.activeCampaignCount})',
                  ),
                _LegendDot(
                  color: AppTheme.eventAccent,
                  label: 'Etkinlik (${metrics.activeEventCount})',
                ),
                _LegendDot(
                  color: AppTheme.announcementAccent,
                  label: 'Duyuru (${metrics.activeAnnouncementCount})',
                ),
                if (metrics.activeJobCount > 0)
                  _LegendDot(
                    color: AppTheme.jobAccent,
                    label: 'İş İlanı (${metrics.activeJobCount})',
                  ),
              ],
            ),
            const Divider(height: 22),
            Row(
              children: [
                Icon(
                  Icons.inventory_2_outlined,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Arşiv: ${metrics.expiredOrClosedPostsCount} süresi dolan/kapatılan • '
                    '${metrics.removedPostsCount} moderasyonla kaldırılan',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChannelEngagementCard extends StatelessWidget {
  const _ChannelEngagementCard({required this.metrics});

  final AdminOverviewMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = metrics.totalActions;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Platform Etkileşim Kanalları',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  '$total aksiyon',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (total > 0)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 10,
                  child: Row(
                    children: [
                      if (metrics.totalWhatsappClicks > 0)
                        Expanded(
                          flex: metrics.totalWhatsappClicks,
                          child: Container(color: const Color(0xFF1F8A4D)),
                        ),
                      if (metrics.totalCallClicks > 0)
                        Expanded(
                          flex: metrics.totalCallClicks,
                          child: Container(color: const Color(0xFF28357A)),
                        ),
                      if (metrics.totalDirectionsClicks > 0)
                        Expanded(
                          flex: metrics.totalDirectionsClicks,
                          child: Container(color: AppTheme.campaignAccent),
                        ),
                      if (metrics.totalShares > 0)
                        Expanded(
                          flex: metrics.totalShares,
                          child: Container(color: AppTheme.eventAccent),
                        ),
                    ],
                  ),
                ),
              )
            else
              Container(
                height: 10,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                _LegendDot(
                  color: const Color(0xFF1F8A4D),
                  label: 'WhatsApp (${metrics.totalWhatsappClicks})',
                ),
                _LegendDot(
                  color: const Color(0xFF28357A),
                  label: 'Arama (${metrics.totalCallClicks})',
                ),
                _LegendDot(
                  color: AppTheme.campaignAccent,
                  label: 'Yol Tarifi (${metrics.totalDirectionsClicks})',
                ),
                _LegendDot(
                  color: AppTheme.eventAccent,
                  label: 'Paylaşım (${metrics.totalShares})',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DistrictCoverageCard extends StatelessWidget {
  const _DistrictCoverageCard({
    required this.districtCounts,
    required this.totalActive,
  });

  final Map<String, int> districtCounts;
  final int totalActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = districtCounts.entries.take(6).toList();
    final maxCount = entries.isEmpty ? 1 : entries.first.value;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'İlçelere Göre Aktif İlanlar',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            for (int i = 0; i < entries.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox(
                    width: 92,
                    child: Text(
                      entries[i].key,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: maxCount > 0 ? entries[i].value / maxCount : 0,
                        minHeight: 8,
                        backgroundColor: AppTheme.adminSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 48,
                    child: Text(
                      '${entries[i].value}',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (districtCounts.length > 6) ...[
              const SizedBox(height: 10),
              Text(
                'Toplam ${districtCounts.length} ilçede $totalActive aktif ilan bulunuyor.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TopPostsCard extends StatelessWidget {
  const _TopPostsCard({required this.posts});

  final List<AdminTopPost> posts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'En Çok İlgi Gören Aktif İlanlar',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            for (int i = 0; i < posts.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
                onTap: () => context.push('/post/${posts[i].id}'),
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: AppTheme.accentForPostType(posts[i].postType)
                      .withValues(alpha: 0.14),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.accentForPostType(posts[i].postType),
                    ),
                  ),
                ),
                title: Text(
                  posts[i].title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${posts[i].businessName} • ${posts[i].district}'
                  '${posts[i].isAutoSynced ? ' • Oto' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${posts[i].viewCount} gör.',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${posts[i].totalActions} aksiyon',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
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

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}
