import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_mode_provider.dart';
import '../../../app/theme.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/business_post.dart';
import 'business_providers.dart';

/// Locale Kurumsal modundaki "Mağazam" ekranı:
/// İşletme kimliği, toplam performans özeti, profil düzenleme, admin kısayolu
/// ve Locale Bireysel moduna tek dokunuşla geçiş.
class BusinessStoreScreen extends ConsumerWidget {
  const BusinessStoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessAsync = ref.watch(myBusinessProvider);
    final postsAsync = ref.watch(myBusinessPostsProvider);
    final profileAsync = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mağazam'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _ModeSwitchHeaderButton(
              label: 'Bireysel',
              onTap: () => ref
                  .read(selectedAppModeProvider.notifier)
                  .switchToIndividual(),
            ),
          ),
        ],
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
          if (business == null) {
            return const SizedBox.shrink();
          }

          final posts = postsAsync.asData?.value ?? const <BusinessPost>[];
          final activeCount = posts.where((p) => p.isCurrentlyActive).length;
          final totalViews =
              posts.fold<int>(0, (sum, p) => sum + p.viewCount);
          final totalWhatsapp =
              posts.fold<int>(0, (sum, p) => sum + p.whatsappClickCount);
          final totalCalls =
              posts.fold<int>(0, (sum, p) => sum + p.callClickCount);
          final totalDirections =
              posts.fold<int>(0, (sum, p) => sum + p.directionsClickCount);
          final totalShares =
              posts.fold<int>(0, (sum, p) => sum + p.shareCount);

          final theme = Theme.of(context);
          final isAdmin = profileAsync.asData?.value?.isAdmin ?? false;

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(myBusinessProvider);
              ref.invalidate(myBusinessPostsProvider);
              await ref.read(myBusinessPostsProvider.future);
            },
            child: ResponsiveCenter(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                children: [
                  // 1. Kurumsal Kimlik Kartı
                  Card(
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
                                radius: 28,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      business.name,
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        StatusPill(
                                          label: business.categoryEnum.label,
                                          icon: business.categoryEnum.icon,
                                          backgroundColor: theme
                                              .colorScheme.primaryContainer,
                                          foregroundColor:
                                              theme.colorScheme.primary,
                                        ),
                                        StatusPill(
                                          label: 'Onaylı',
                                          icon: Icons.verified_rounded,
                                          backgroundColor:
                                              const Color(0xFFE7F6EC),
                                          foregroundColor:
                                              const Color(0xFF0F7A43),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      context.push('/business/${business.id}'),
                                  icon: const Icon(
                                    Icons.visibility_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Önizle'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () =>
                                      context.push('/business-apply?edit=1'),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Profili Düzenle'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. Toplam Performans Özeti
                  const SizedBox(height: 18),
                  Text(
                    'Toplam Performans',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.campaign_outlined,
                                  label: 'Aktif İlan',
                                  value: '$activeCount / 5',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.visibility_outlined,
                                  label: 'Toplam Görünme',
                                  value: '$totalViews',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.chat_outlined,
                                  label: 'WhatsApp',
                                  value: '$totalWhatsapp',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.call_outlined,
                                  label: 'Arama',
                                  value: '$totalCalls',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.directions_outlined,
                                  label: 'Yol Tarifi',
                                  value: '$totalDirections',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.share_outlined,
                                  label: 'Paylaşım',
                                  value: '$totalShares',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 3. Mod Geçişi & Yönetim
                  const SizedBox(height: 18),
                  Card(
                    color: const Color(0xFFFAF7F2),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: ClipOval(
                        child: Image.asset(
                          'assets/icon/locale_logo.png',
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                        ),
                      ),
                      title: const Text(
                        'Locale Bireysel\'e Geç',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: const Text(
                        'Şehirdeki kampanya, etkinlik ve iş ilanlarını keşfet',
                      ),
                      trailing: const Icon(Icons.swap_horiz_rounded),
                      onTap: () => ref
                          .read(selectedAppModeProvider.notifier)
                          .switchToIndividual(),
                    ),
                  ),

                  if (isAdmin) ...[
                    const SizedBox(height: 12),
                    Card(
                      color: theme.colorScheme.secondaryContainer,
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: Icon(
                          Icons.admin_panel_settings_outlined,
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                        title: const Text(
                          AppStrings.adminModerationCta,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text(
                          'Bekleyen başvuruları ve şikayetleri yönet',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push('/admin'),
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await ref
                          .read(selectedAppModeProvider.notifier)
                          .switchToIndividual();
                      await ref.read(profileRepositoryProvider).signOut();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Çıkış yapıldı.')),
                      );
                    },
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text(AppStrings.signOut),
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

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.businessSurface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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

class _ModeSwitchHeaderButton extends StatelessWidget {
  const _ModeSwitchHeaderButton({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.swap_horiz_rounded, size: 16, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
