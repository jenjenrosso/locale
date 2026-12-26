import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/loading_skeleton.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../feed/presentation/widgets/post_card.dart';
import 'auth_sheet.dart';
import 'profile_providers.dart';

class SavedPostsScreen extends ConsumerWidget {
  const SavedPostsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentAuthUserProvider);

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.navSaved)),
      body: ResponsiveCenter(
        child: user == null
            ? EmptyStateView(
                icon: Icons.bookmark_border_rounded,
                title: 'Favori etkinlik ve duyurularını topla',
                subtitle:
                    'Beğendiğin şehir etkinliklerini ve topluluk duyurularını kaybetmemek için giriş yapıp kaydedebilirsin.',
                actionLabel: 'Giriş Yap / Kayıt Ol',
                onAction: () => showAuthSheet(
                  context,
                  message: AppStrings.loginRequiredToSave,
                ),
              )
            : _SignedInSavedList(),
      ),
    );
  }
}

class _SignedInSavedList extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedAsync = ref.watch(savedFeedPostsProvider);

    return savedAsync.when(
      loading: () => const FeedLoadingSkeleton(itemCount: 3),
      error: (_, _) => ErrorStateView(
        onRetry: () => ref.invalidate(savedFeedPostsProvider),
      ),
      data: (posts) {
        if (posts.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(savedPostIdsProvider);
              ref.invalidate(savedFeedPostsProvider);
              await ref.read(savedFeedPostsProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 48),
                EmptyStateView(
                  icon: Icons.bookmark_add_outlined,
                  title: 'Henüz kaydettiğin paylaşım yok',
                  subtitle:
                      'Keşfet akışındaki etkinlik ve duyurularda yer imi simgesine dokunarak beğendiklerini buraya ekleyebilirsin.',
                  actionLabel: 'Keşfet\'e Göz At',
                  onAction: () => context.go('/'),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(savedPostIdsProvider);
            ref.invalidate(savedFeedPostsProvider);
            await ref.read(savedFeedPostsProvider.future);
          },
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            itemCount: posts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              final post = posts[index];
              return PostCard(
                post: post,
                isSaved: true,
                onToggleSave: () =>
                    ref.read(savedPostIdsProvider.notifier).toggle(post.id),
                onTap: () => context.push('/post/${post.id}'),
              );
            },
          ),
        );
      },
    );
  }
}
