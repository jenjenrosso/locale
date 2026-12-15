import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_strings.dart';
import '../features/admin/presentation/admin_content_screen.dart';
import '../features/admin/presentation/admin_moderation_screen.dart';
import '../features/admin/presentation/admin_overview_screen.dart';
import '../features/admin/presentation/admin_providers.dart';
import '../features/admin/presentation/admin_settings_screen.dart';
import '../features/business/presentation/business_application_screen.dart';
import '../features/business/presentation/business_dashboard_screen.dart';
import '../features/business/presentation/business_profile_screen.dart';
import '../features/business/presentation/business_store_screen.dart';
import '../features/business/presentation/post_editor_screen.dart';
import '../features/cities/presentation/cities_providers.dart';
import '../features/cities/presentation/city_selection_screen.dart';
import '../features/feed/presentation/discover_screen.dart';
import '../features/feed/presentation/post_detail_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/profile/presentation/saved_posts_screen.dart';
import 'app_mode_provider.dart';
import 'theme.dart';

class _RouterRefreshListenable extends ChangeNotifier {
  _RouterRefreshListenable(Ref ref) {
    ref.listen<String?>(selectedCityIdProvider, (_, _) {
      notifyListeners();
    });
    ref.listen<AppMode>(effectiveAppModeProvider, (_, _) {
      notifyListeners();
    });
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _RouterRefreshListenable(ref);
  ref.onDispose(refreshListenable.dispose);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final selectedCityId = ref.read(selectedCityIdProvider);
      final location = state.matchedLocation;

      if ((selectedCityId == null || selectedCityId.isEmpty) &&
          location != '/select-city') {
        return '/select-city';
      }

      final mode = ref.read(effectiveAppModeProvider);
      final isIndividualShell =
          location == '/' || location == '/saved' || location == '/profile';
      final isBusinessShell = location.startsWith('/biz/');
      final isAdminShell = location == '/admin' || location.startsWith('/admin/');

      if (mode == AppMode.admin && (isIndividualShell || isBusinessShell)) {
        return '/admin/overview';
      }
      if (mode == AppMode.business && (isIndividualShell || isAdminShell)) {
        return '/biz/posts';
      }
      if (mode == AppMode.individual && (isBusinessShell || isAdminShell)) {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/select-city',
        builder: (context, state) {
          final allowBack = state.uri.queryParameters['allowBack'] == '1';
          return CitySelectionScreen(allowBack: allowBack);
        },
      ),
      // 1. LOCALE BİREYSEL SHELL (3 sade sekme: Keşfet · Kaydedilenler · Profil)
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _IndividualShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const DiscoverScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/saved',
                builder: (context, state) => const SavedPostsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      // 2. LOCALE KURUMSAL SHELL (Tamamen ayrı arayüz: İlanlarım · [ + ] · Mağazam)
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _BusinessShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/biz/posts',
                builder: (context, state) =>
                    const BusinessDashboardScreen(embeddedInShell: true),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/biz/store',
                builder: (context, state) => const BusinessStoreScreen(),
              ),
            ],
          ),
        ],
      ),
      // 3. LOCALE YÖNETİCİ SHELL (Tamamen ayrı 3. arayüz: Genel Bakış · Moderasyon · İçerikler · Yönetim)
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _AdminShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/overview',
                builder: (context, state) => const AdminOverviewScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/moderation',
                builder: (context, state) =>
                    const AdminModerationScreen(embeddedInShell: true),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/content',
                builder: (context, state) => const AdminContentScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/settings',
                builder: (context, state) => const AdminSettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      // Eski /admin kısayolunu 3. arayüzün ana sekmesine yönlendir
      GoRoute(
        path: '/admin',
        redirect: (_, _) => '/admin/overview',
      ),
      // Ortak detay ve düzenleme ekranları
      GoRoute(
        path: '/post/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return PostDetailScreen(postId: id);
        },
      ),
      GoRoute(
        path: '/business/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return BusinessProfileScreen(businessId: id);
        },
      ),
      GoRoute(
        path: '/business-apply',
        builder: (context, state) {
          final isEdit = state.uri.queryParameters['edit'] == '1';
          return BusinessApplicationScreen(isEditProfileMode: isEdit);
        },
      ),
      GoRoute(
        path: '/business-dashboard',
        builder: (context, state) => const BusinessDashboardScreen(),
      ),
      GoRoute(
        path: '/post-editor',
        builder: (context, state) {
          final args = state.extra is PostEditorArgs
              ? state.extra as PostEditorArgs
              : null;
          return PostEditorScreen(args: args);
        },
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

class _IndividualShellScaffold extends StatelessWidget {
  const _IndividualShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: AppStrings.navDiscover,
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border_rounded),
            selectedIcon: Icon(Icons.bookmark_rounded),
            label: AppStrings.navSaved,
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: AppStrings.navProfile,
          ),
        ],
      ),
    );
  }
}

/// Locale Kurumsal alt menüsü: sol "İlanlarım", ortada yuvarlak bordo "+"
/// (Yeni İlan), sağda "Mağazam".
class _BusinessShellScaffold extends StatelessWidget {
  const _BusinessShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final current = navigationShell.currentIndex;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFD9DFE7))),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 70,
            child: Row(
              children: [
                Expanded(
                  child: _BusinessNavItem(
                    icon: current == 0
                        ? Icons.campaign_rounded
                        : Icons.campaign_outlined,
                    label: 'İlanlarım',
                    selected: current == 0,
                    onTap: () => navigationShell.goBranch(
                      0,
                      initialLocation: current == 0,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Semantics(
                    button: true,
                    label: 'Yeni İlan Yayınla',
                    child: Material(
                      color: AppTheme.brandCrimson,
                      shape: const CircleBorder(),
                      elevation: 3,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => context.push('/post-editor'),
                        child: const SizedBox(
                          width: 54,
                          height: 54,
                          child: Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _BusinessNavItem(
                    icon: current == 1
                        ? Icons.storefront_rounded
                        : Icons.storefront_outlined,
                    label: 'Mağazam',
                    selected: current == 1,
                    onTap: () => navigationShell.goBranch(
                      1,
                      initialLocation: current == 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BusinessNavItem extends StatelessWidget {
  const _BusinessNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppTheme.businessSlateDark
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFE2E7F0) : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, size: 22, color: color),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Locale Yönetici (3. Arayüz) alt menüsü: Genel Bakış · Moderasyon · İçerikler · Yönetim.
class _AdminShellScaffold extends ConsumerWidget {
  const _AdminShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingCount =
        ref.watch(pendingBusinessesProvider).asData?.value.length ?? 0;
    final reportsCount =
        ref.watch(openReportsProvider).asData?.value.length ?? 0;
    final queueCount = pendingCount + reportsCount;

    Widget moderationIcon(IconData icon) {
      if (queueCount <= 0) return Icon(icon);
      return Badge.count(
        count: queueCount,
        child: Icon(icon),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Genel Bakış',
          ),
          NavigationDestination(
            icon: moderationIcon(Icons.shield_outlined),
            selectedIcon: moderationIcon(Icons.shield_rounded),
            label: 'Moderasyon',
          ),
          const NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2_rounded),
            label: 'İçerikler',
          ),
          const NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Yönetim',
          ),
        ],
      ),
    );
  }
}
