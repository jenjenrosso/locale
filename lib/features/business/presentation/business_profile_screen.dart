import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/utils/external_launcher.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../feed/presentation/feed_providers.dart';
import '../../feed/presentation/widgets/post_card.dart';
import '../../profile/presentation/auth_sheet.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/business.dart';
import 'business_providers.dart';

class BusinessProfileScreen extends ConsumerWidget {
  const BusinessProfileScreen({super.key, required this.businessId});

  final String businessId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessAsync = ref.watch(businessByIdProvider(businessId));
    final postsAsync = ref.watch(businessActivePostsProvider(businessId));
    final savedIds = ref.watch(savedPostIdsProvider).asData?.value ?? <String>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Kurumsal Profil')),
      body: businessAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorStateView(
          onRetry: () {
            ref.invalidate(businessByIdProvider(businessId));
            ref.invalidate(businessActivePostsProvider(businessId));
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

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(businessByIdProvider(businessId));
              ref.invalidate(businessActivePostsProvider(businessId));
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                _BusinessHeaderCard(business: business),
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
                    onRetry: () =>
                        ref.invalidate(businessActivePostsProvider(businessId)),
                  ),
                  data: (posts) {
                    if (posts.isEmpty) {
                      return const EmptyStateView(
                        icon: Icons.campaign_outlined,
                        title: 'Aktif ilan bulunmuyor',
                        subtitle:
                            'Bu işletmenin şu anda yayında olan bir kampanya, etkinlik veya iş ilanı yok.',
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
          );
        },
      ),
    );
  }
}

class _BusinessHeaderCard extends StatelessWidget {
  const _BusinessHeaderCard({required this.business});

  final Business business;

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
