import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../domain/city.dart';
import 'cities_providers.dart';

class CitySelectionScreen extends ConsumerWidget {
  const CitySelectionScreen({super.key, this.allowBack = false});

  final bool allowBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final citiesAsync = ref.watch(citiesListProvider);
    final selectedCityId = ref.watch(selectedCityIdProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: allowBack
          ? AppBar(title: const Text(AppStrings.changeCity))
          : null,
      body: SafeArea(
        child: citiesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ErrorStateView(
            onRetry: () => ref.invalidate(citiesListProvider),
          ),
          data: (cities) => ResponsiveCenter(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Image.asset(
                            'assets/icon/locale_logo.png',
                            width: 64,
                            height: 64,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          AppStrings.selectCityTitle,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppStrings.selectCitySubtitle,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  sliver: SliverList.separated(
                    itemCount: cities.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final city = cities[index];
                      final isSelected = city.id == selectedCityId;
                      return _CityCard(
                        city: city,
                        isSelected: isSelected,
                        onTap: () => _onCityTap(context, ref, city),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onCityTap(
    BuildContext context,
    WidgetRef ref,
    City city,
  ) async {
    if (!city.isActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${city.name} çok yakında ${AppStrings.appName}\'de açılacak!',
          ),
        ),
      );
      return;
    }

    await ref.read(selectedCityIdProvider.notifier).selectCity(city.id);
    if (!context.mounted) return;
    if (allowBack && context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }
}

class _CityCard extends StatelessWidget {
  const _CityCard({
    required this.city,
    required this.isSelected,
    required this.onTap,
  });

  final City city;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = city.isActive;

    return Card(
      clipBehavior: Clip.antiAlias,
      color: active
          ? (isSelected
              ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
              : Colors.white)
          : theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isSelected
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
          width: isSelected ? 1.8 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: active
                    ? theme.colorScheme.primaryContainer
                    : theme.colorScheme.surfaceContainerHighest,
                child: Icon(
                  active ? Icons.place_rounded : Icons.schedule_rounded,
                  color: active
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          city.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: active
                                ? theme.colorScheme.onSurface
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(
                          label: active
                              ? AppStrings.activeCityBadge
                              : AppStrings.comingSoon,
                          backgroundColor: active
                              ? theme.colorScheme.primary.withValues(alpha: 0.12)
                              : theme.colorScheme.surfaceContainerHighest,
                          foregroundColor: active
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      active
                          ? '${city.districts.length} ilçe • Kampanya, etkinlik ve iş ilanları'
                          : 'Yakında bu şehirde de yayında olacağız',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                isSelected
                    ? Icons.check_circle_rounded
                    : (active
                        ? Icons.arrow_forward_ios_rounded
                        : Icons.lock_clock_outlined),
                size: isSelected ? 24 : 18,
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
