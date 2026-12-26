import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../business/domain/business.dart';
import '../../feed/presentation/feed_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/admin_report.dart';
import 'admin_providers.dart';

class AdminModerationScreen extends ConsumerWidget {
  const AdminModerationScreen({
    super.key,
    this.embeddedInShell = false,
  });

  /// 3. Arayüz (`Locale Yönetici`) alt menüsü içinde açıldığında otomatik geri oku
  /// gizlenir ve diğer yönetici verileriyle birlikte senkronize çalışır.
  final bool embeddedInShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final pendingAsync = ref.watch(pendingBusinessesProvider);
    final reportsAsync = ref.watch(openReportsProvider);

    final pendingCount = pendingAsync.asData?.value.length ?? 0;
    final reportsCount = reportsAsync.asData?.value.length ?? 0;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !embeddedInShell,
          title: const Text('Moderasyon'),
          bottom: TabBar(
            tabs: [
              Tab(text: 'Başvurular ($pendingCount)'),
              Tab(text: 'Şikayetler ($reportsCount)'),
            ],
          ),
        ),
        body: profileAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => ErrorStateView(
            onRetry: () => ref.invalidate(userProfileProvider),
          ),
          data: (profile) {
            if (profile == null || !profile.isAdmin) {
              return const EmptyStateView(
                icon: Icons.lock_outline_rounded,
                title: 'Yetkisiz erişim',
                subtitle: 'Bu ekran yalnızca yönetici hesapları içindir.',
              );
            }

            return const TabBarView(
              children: [
                _PendingBusinessesTab(),
                _OpenReportsTab(),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PendingBusinessesTab extends ConsumerWidget {
  const _PendingBusinessesTab();

  Future<void> _approve(
    BuildContext context,
    WidgetRef ref,
    Business business,
  ) async {
    try {
      await ref.read(adminRepositoryProvider).reviewBusiness(
            businessId: business.id,
            approve: true,
          );
      ref.invalidate(pendingBusinessesProvider);
      ref.invalidate(adminAllBusinessesProvider);
      ref.invalidate(adminOverviewProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${business.name} onaylandı.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Onay başarısız: $e')),
      );
    }
  }

  Future<void> _reject(
    BuildContext context,
    WidgetRef ref,
    Business business,
  ) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${business.name} — Reddet'),
        content: TextField(
          controller: controller,
          maxLength: 500,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Ret nedeni (zorunlu) *',
            hintText: 'Örn. Telefon numarası doğrulanamadı.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              Navigator.of(context).pop(text);
            },
            child: const Text('Reddet'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (reason == null || reason.isEmpty || !context.mounted) return;

    try {
      await ref.read(adminRepositoryProvider).reviewBusiness(
            businessId: business.id,
            approve: false,
            rejectionReason: reason,
          );
      ref.invalidate(pendingBusinessesProvider);
      ref.invalidate(adminAllBusinessesProvider);
      ref.invalidate(adminOverviewProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${business.name} reddedildi.')),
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
    final pendingAsync = ref.watch(pendingBusinessesProvider);

    return pendingAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => ErrorStateView(
        onRetry: () => ref.invalidate(pendingBusinessesProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(pendingBusinessesProvider);
              await ref.read(pendingBusinessesProvider.future);
            },
            child: ResponsiveCenter(
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 40),
                  EmptyStateView(
                    icon: Icons.verified_outlined,
                    title: 'Bekleyen başvuru yok',
                    subtitle: 'Tüm topluluk hesabı başvuruları incelendi.',
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(pendingBusinessesProvider);
            await ref.read(pendingBusinessesProvider.future);
          },
          child: ResponsiveCenter(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final biz = items[index];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            BusinessAvatar(
                              name: biz.name,
                              logoUrl: biz.logoUrl,
                              radius: 22,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    biz.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    '${biz.categoryEnum.label} • ${biz.district} (${biz.cityId})',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (biz.description.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(biz.description),
                        ],
                        if (biz.address != null &&
                            biz.address!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Adres: ${biz.address}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            ActionChip(
                              avatar: const Icon(Icons.call_outlined, size: 16),
                              label: Text(biz.phone),
                              onPressed: () =>
                                  ExternalLauncher.openPhoneDialer(biz.phone),
                            ),
                            if (biz.instagramHandle != null)
                              ActionChip(
                                avatar: const Icon(
                                  Icons.camera_alt_outlined,
                                  size: 16,
                                ),
                                label: Text('@${biz.instagramHandle}'),
                                onPressed: () => ExternalLauncher.openInstagram(
                                  biz.instagramHandle!,
                                ),
                              ),
                            if (biz.mapsUrl != null)
                              ActionChip(
                                avatar:
                                    const Icon(Icons.map_outlined, size: 16),
                                label: const Text('Harita'),
                                onPressed: () =>
                                    ExternalLauncher.openMapsUrl(biz.mapsUrl!),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _reject(context, ref, biz),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor:
                                      Theme.of(context).colorScheme.error,
                                ),
                                child: const Text('Reddet'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                onPressed: () => _approve(context, ref, biz),
                                child: const Text('Onayla'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _OpenReportsTab extends ConsumerWidget {
  const _OpenReportsTab();

  Future<void> _resolve(
    BuildContext context,
    WidgetRef ref,
    AdminReport report, {
    required bool removePost,
  }) async {
    try {
      await ref.read(adminRepositoryProvider).resolveReport(
            reportId: report.id,
            removePost: removePost,
          );
      ref.invalidate(openReportsProvider);
      ref.invalidate(adminOverviewProvider);
      if (removePost) {
        ref.invalidate(adminAllActivePostsProvider);
        ref.invalidate(feedListProvider);
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            removePost
                ? 'İlan kaldırıldı ve şikayet kapatıldı.'
                : 'Şikayet yok sayıldı.',
          ),
        ),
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
    final reportsAsync = ref.watch(openReportsProvider);

    return reportsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => ErrorStateView(
        onRetry: () => ref.invalidate(openReportsProvider),
      ),
      data: (reports) {
        if (reports.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(openReportsProvider);
              await ref.read(openReportsProvider.future);
            },
            child: ResponsiveCenter(
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 40),
                  EmptyStateView(
                    icon: Icons.shield_outlined,
                    title: 'Açık şikayet yok',
                    subtitle:
                        'Şu anda incelenmeyi bekleyen bir ilan şikayeti bulunmuyor.',
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(openReportsProvider);
            await ref.read(openReportsProvider.future);
          },
          child: ResponsiveCenter(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: reports.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final r = reports[index];
                final theme = Theme.of(context);
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StatusPill(
                              label: r.reasonEnum.label,
                              icon: Icons.flag_outlined,
                              backgroundColor: theme.colorScheme.errorContainer,
                              foregroundColor:
                                  theme.colorScheme.onErrorContainer,
                            ),
                            const Spacer(),
                            Text(
                              DateFormatters.formatDate(r.createdAt),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          r.postTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${r.businessName} • ${r.postTypeEnum.singularLabel}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (r.note.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('Kullanıcı notu: ${r.note}'),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Text(
                          r.postDescription,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    _resolve(context, ref, r, removePost: false),
                                child: const Text('Yok Say'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: theme.colorScheme.error,
                                  foregroundColor: theme.colorScheme.onError,
                                ),
                                onPressed: () =>
                                    _resolve(context, ref, r, removePost: true),
                                child: const Text('İlanı Kaldır'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
