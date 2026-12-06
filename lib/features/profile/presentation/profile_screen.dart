import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/constants/business_categories.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../business/domain/business.dart';
import '../../business/presentation/business_providers.dart';
import '../../cities/presentation/cities_providers.dart';
import '../../feed/presentation/widgets/post_card.dart';
import 'auth_sheet.dart';
import 'profile_providers.dart';

final _packageInfoProvider = FutureProvider<PackageInfo>(
  (ref) => PackageInfo.fromPlatform(),
);

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentAuthUserProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final myBusinessAsync = ref.watch(myBusinessProvider);
    final selectedCity = ref.watch(selectedCityProvider);
    final selectedCityId = ref.watch(selectedCityIdProvider);
    final notifPrefs = ref.watch(notificationPrefsProvider);
    final notifService = ref.watch(notificationServiceProvider);
    final packageInfo = ref.watch(_packageInfoProvider).asData?.value;

    final theme = Theme.of(context);
    final cityName = selectedCity?.name ??
        (selectedCityId == 'canakkale' ? 'Çanakkale' : (selectedCityId ?? 'Seçilmedi'));

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.profileTitle)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(userProfileProvider);
          ref.invalidate(myBusinessProvider);
          ref.invalidate(savedPostIdsProvider);
          ref.invalidate(savedFeedPostsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            // 1. Hesap / Giriş Bölümü
            if (user == null)
              _GuestSignInCard(
                onGoogle: () async {
                  try {
                    await ref.read(profileRepositoryProvider).signInWithGoogle();
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Google ile giriş başarısız: $e')),
                    );
                  }
                },
                onEmail: () => showAuthSheet(context),
              )
            else ...[
              _UserHeaderCard(
                fullName: profileAsync.asData?.value?.fullName ??
                    user.userMetadata?['full_name'] as String? ??
                    'Locale Kullanıcısı',
                email: user.email ?? '',
                isAdmin: profileAsync.asData?.value?.isAdmin ?? false,
              ),
              const SizedBox(height: 14),
              // Kurumsal hesap geçiş kartı (duruma göre tek net aksiyon)
              _BusinessActionCard(
                businessAsync: myBusinessAsync,
                onTapApplyOrPending: () => context.push('/business-apply'),
                onTapDashboard: () => context.push('/business-dashboard'),
              ),
              if (profileAsync.asData?.value?.isAdmin ?? false) ...[
                const SizedBox(height: 12),
                Card(
                  color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.55),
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
                      'Bekleyen başvuruları ve şikayetleri incele',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/admin'),
                  ),
                ),
              ],
            ],

            // 2. Kaydedilen İlanlar (yalnızca giriş yapıldığında)
            if (user != null) ...[
              const SizedBox(height: 22),
              Text(
                'Kaydedilen İlanlar',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              const _SavedPostsSection(),
            ],

            // 3. Şehir & Bildirim Tercihleri (girişsiz de çalışır)
            const SizedBox(height: 22),
            Text(
              AppStrings.notificationsSectionTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppStrings.notificationsSectionSubtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  for (int i = 0; i < PostType.values.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    SwitchListTile(
                      secondary: Icon(PostType.values[i].icon),
                      title: Text(PostType.values[i].tabLabel),
                      subtitle: Text('$cityName ${PostType.values[i].tabLabel.toLowerCase()}'),
                      value: notifPrefs[PostType.values[i]] ?? false,
                      onChanged: (val) async {
                        final ok = await ref
                            .read(notificationPrefsProvider.notifier)
                            .toggle(
                              cityId: selectedCityId,
                              type: PostType.values[i],
                              enabled: val,
                            );
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Bildirim izni verilmedi. Cihaz ayarlarından bildirimlere izin verebilirsin.',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                  if (!notifService.isAvailable)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 16,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              AppStrings.notificationsUnavailable,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            // 4. Şehir & Yasal
            const SizedBox(height: 22),
            Text(
              AppStrings.legalSectionTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: const Text(AppStrings.changeCity),
                    subtitle: Text('Seçili şehir: $cityName'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/select-city?allowBack=1'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: const Text(AppStrings.privacyPolicy),
                    trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                    onTap: () =>
                        ExternalLauncher.openWebUrl(AppConfig.privacyPolicyUrl),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.verified_user_outlined),
                    title: const Text(AppStrings.kvkkNotice),
                    trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                    onTap: () =>
                        ExternalLauncher.openWebUrl(AppConfig.kvkkUrl),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: const Text(AppStrings.termsOfUse),
                    trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                    onTap: () =>
                        ExternalLauncher.openWebUrl(AppConfig.termsUrl),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: const Text('Uygulama Sürümü'),
                    trailing: Text(
                      packageInfo != null
                          ? 'v${packageInfo.version} (${packageInfo.buildNumber})'
                          : 'v1.0.0',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 5. Çıkış ve Hesap Silme (Play Politikası gereği zorunlu)
            if (user != null) ...[
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(profileRepositoryProvider).signOut();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Çıkış yapıldı.')),
                  );
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text(AppStrings.signOut),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => _confirmDeleteAccount(context, ref),
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Text(AppStrings.deleteAccount),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.deleteAccountConfirmTitle),
        content: const Text(AppStrings.deleteAccountConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Kalıcı Olarak Sil'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(profileRepositoryProvider).deleteMyAccount();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hesabın ve verilerin kalıcı olarak silindi.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hesap silinemedi: $e')),
      );
    }
  }
}

class _GuestSignInCard extends StatelessWidget {
  const _GuestSignInCard({
    required this.onGoogle,
    required this.onEmail,
  });

  final VoidCallback onGoogle;
  final VoidCallback onEmail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.signInPromptTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppStrings.signInPromptBody,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onGoogle,
              icon: const Icon(Icons.g_mobiledata_rounded, size: 26),
              label: const Text(AppStrings.continueWithGoogle),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onEmail,
              icon: const Icon(Icons.email_outlined, size: 18),
              label: const Text(AppStrings.continueWithEmail),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserHeaderCard extends StatelessWidget {
  const _UserHeaderCard({
    required this.fullName,
    required this.email,
    required this.isAdmin,
  });

  final String fullName;
  final String email;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            BusinessAvatar(name: fullName, radius: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          fullName,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (isAdmin) ...[
                        const SizedBox(width: 8),
                        StatusPill(
                          label: 'Admin',
                          backgroundColor: theme.colorScheme.primaryContainer,
                          foregroundColor: theme.colorScheme.primary,
                        ),
                      ],
                    ],
                  ),
                  if (email.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      email,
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
      ),
    );
  }
}

class _BusinessActionCard extends StatelessWidget {
  const _BusinessActionCard({
    required this.businessAsync,
    required this.onTapApplyOrPending,
    required this.onTapDashboard,
  });

  final AsyncValue<Business?> businessAsync;
  final VoidCallback onTapApplyOrPending;
  final VoidCallback onTapDashboard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return businessAsync.when(
      loading: () => const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (business) {
        if (business == null) {
          return Card(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(
                Icons.storefront_outlined,
                color: theme.colorScheme.primary,
              ),
              title: const Text(
                AppStrings.applyBusinessCta,
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'İşletme, kurum veya kulüp adına ücretsiz ilan yayınla',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onTapApplyOrPending,
            ),
          );
        }

        if (business.isApproved) {
          return Card(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: BusinessAvatar(
                name: business.name,
                logoUrl: business.logoUrl,
                radius: 20,
              ),
              title: const Text(
                AppStrings.myBusinessDashboardCta,
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('${business.name} • Onaylı kurumsal hesap'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onTapDashboard,
            ),
          );
        }

        if (business.isPending) {
          return Card(
            color: const Color(0xFFFFF8EB),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: const Icon(
                Icons.hourglass_top_rounded,
                color: Color(0xFFB54708),
              ),
              title: const Text(
                AppStrings.applicationPendingCta,
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('${business.name} • Genellikle 24 saat içinde onaylanır'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onTapApplyOrPending,
            ),
          );
        }

        return Card(
          color: theme.colorScheme.errorContainer.withValues(alpha: 0.45),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: Icon(
              Icons.error_outline_rounded,
              color: theme.colorScheme.error,
            ),
            title: const Text(
              AppStrings.applicationRejectedCta,
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              business.rejectionReason ?? 'Başvurunu düzenleyip tekrar gönderebilirsin.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onTapApplyOrPending,
          ),
        );
      },
    );
  }
}

class _SavedPostsSection extends ConsumerWidget {
  const _SavedPostsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedAsync = ref.watch(savedFeedPostsProvider);
    return savedAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => ErrorStateView(
        onRetry: () => ref.invalidate(savedFeedPostsProvider),
      ),
      data: (posts) {
        if (posts.isEmpty) {
          return const Card(
            child: EmptyStateView(
              icon: Icons.bookmark_border_rounded,
              title: 'Henüz kaydettiğin ilan yok',
              subtitle:
                  'Beğendiğin kampanya, etkinlik ve iş ilanlarını yer imi simgesiyle buraya kaydedebilirsin.',
            ),
          );
        }

        return Column(
          children: [
            for (int i = 0; i < posts.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              PostCard(
                post: posts[i],
                isSaved: true,
                onToggleSave: () =>
                    ref.read(savedPostIdsProvider.notifier).toggle(posts[i].id),
                onTap: () => context.push('/post/${posts[i].id}'),
              ),
            ],
          ],
        );
      },
    );
  }
}
