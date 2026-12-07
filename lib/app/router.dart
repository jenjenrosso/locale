import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_strings.dart';
import '../features/admin/presentation/admin_moderation_screen.dart';
import '../features/business/presentation/business_application_screen.dart';
import '../features/business/presentation/business_dashboard_screen.dart';
import '../features/business/presentation/business_hub_screen.dart';
import '../features/business/presentation/business_profile_screen.dart';
import '../features/business/presentation/post_editor_screen.dart';
import '../features/cities/presentation/cities_providers.dart';
import '../features/cities/presentation/city_selection_screen.dart';
import '../features/feed/presentation/discover_screen.dart';
import '../features/feed/presentation/post_detail_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/profile/presentation/saved_posts_screen.dart';

class _CityRefreshListenable extends ChangeNotifier {
  _CityRefreshListenable(Ref ref) {
    ref.listen<String?>(selectedCityIdProvider, (_, _) {
      notifyListeners();
    });
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _CityRefreshListenable(ref);
  ref.onDispose(refreshListenable.dispose);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final selectedCityId = ref.read(selectedCityIdProvider);
      final goingToCitySelect = state.matchedLocation == '/select-city';

      if ((selectedCityId == null || selectedCityId.isEmpty) &&
          !goingToCitySelect) {
        return '/select-city';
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
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _MainShellScaffold(navigationShell: navigationShell);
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
                path: '/business-hub',
                builder: (context, state) => const BusinessHubScreen(),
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
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminModerationScreen(),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

class _MainShellScaffold extends StatelessWidget {
  const _MainShellScaffold({required this.navigationShell});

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
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront_rounded),
            label: AppStrings.navBusiness,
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
