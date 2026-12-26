import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/utils/geo_utils.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../feed/presentation/location_providers.dart';
import '../domain/city.dart';
import 'cities_providers.dart';

/// 81 il destekli akıllı şehir seçici:
/// - "Konumumdan Şehri Bul" (GPS → en yakın il merkezi)
/// - Türkçe karakter duyarsız + plaka kodlu canlı arama (`34`, `izmir`, `çanakkale`)
/// - Aktif şehirler üstte, pasifler altta
class CitySelectionScreen extends ConsumerStatefulWidget {
  const CitySelectionScreen({super.key, this.allowBack = false});

  final bool allowBack;

  @override
  ConsumerState<CitySelectionScreen> createState() =>
      _CitySelectionScreenState();
}

class _CitySelectionScreenState extends ConsumerState<CitySelectionScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _locatingCity = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _detectNearestCity(List<City> cities) async {
    if (_locatingCity) return;
    setState(() => _locatingCity = true);
    try {
      final res =
          await ref.read(userLocationProvider.notifier).requestCurrentLocation();
      if (!mounted) return;
      if (res != LocationRequestResult.granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Konum izni alınamadı. Aşağıdan şehrini arayarak seçebilirsin.',
            ),
          ),
        );
        return;
      }

      final userPoint = ref.read(userLocationProvider);
      if (userPoint == null) return;

      City? closest;
      var bestDist = double.infinity;
      for (final city in cities) {
        if (!city.isActive) continue;
        if (city.centerLat == null || city.centerLng == null) continue;
        final d = GeoUtils.distanceMeters(userPoint, city.centerPoint);
        if (d < bestDist) {
          bestDist = d;
          closest = city;
        }
      }

      if (closest == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Konumuna en yakın aktif şehir bulunamadı.'),
          ),
        );
        return;
      }

      await _onCityTap(closest);
    } finally {
      if (mounted) setState(() => _locatingCity = false);
    }
  }

  Future<void> _onCityTap(City city) async {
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
    if (!mounted) return;
    if (widget.allowBack && context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  List<City> _filterCities(List<City> cities) {
    final normQ = GeoUtils.normalizeTr(_query);
    final rawQ = _query.trim();
    if (normQ.isEmpty) return cities;
    return cities.where((city) {
      final normName = GeoUtils.normalizeTr(city.name);
      final normId = GeoUtils.normalizeTr(city.id);
      if (normName.contains(normQ) || normId.contains(normQ)) return true;
      if (city.plateCode != null) {
        if (city.plateLabel == rawQ || city.plateCode.toString() == rawQ) {
          return true;
        }
      }
      return false;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final citiesAsync = ref.watch(citiesListProvider);
    final selectedCityId = ref.watch(selectedCityIdProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: widget.allowBack
          ? AppBar(title: const Text(AppStrings.changeCity))
          : null,
      body: SafeArea(
        child: citiesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ErrorStateView(
            onRetry: () => ref.invalidate(citiesListProvider),
          ),
          data: (cities) {
            final filtered = _filterCities(cities);
            final activeTotal = cities.where((c) => c.isActive).length;

            return ResponsiveCenter(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!widget.allowBack) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Image.asset(
                                'assets/icon/locale_logo.png',
                                width: 58,
                                height: 58,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  AppStrings.selectCityTitle,
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ),
                              StatusPill(
                                label: '$activeTotal il aktif',
                                icon: Icons.public_rounded,
                                backgroundColor:
                                    theme.colorScheme.primaryContainer,
                                foregroundColor: theme.colorScheme.primary,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            AppStrings.selectCitySubtitle,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          // Konumdan otomatik şehir algılama
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.tonalIcon(
                              onPressed: _locatingCity
                                  ? null
                                  : () => _detectNearestCity(cities),
                              icon: _locatingCity
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.my_location_rounded,
                                      size: 18),
                              label: Text(
                                _locatingCity
                                    ? 'Konumun bulunuyor...'
                                    : 'Konumumdan Şehri Bul',
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          // 81 il canlı arama kutusu
                          TextField(
                            controller: _searchController,
                            onChanged: (v) => setState(() => _query = v),
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Şehir adı veya plaka kodu ara (ör. İzmir, 17, 34)...',
                              prefixIcon:
                                  const Icon(Icons.search_rounded, size: 20),
                              suffixIcon: _query.isNotEmpty
                                  ? IconButton(
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _query = '');
                                      },
                                      icon: const Icon(Icons.close_rounded,
                                          size: 18),
                                    )
                                  : null,
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (filtered.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Aramanla eşleşen şehir bulunamadı.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      sliver: SliverList.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final city = filtered[index];
                          final isSelected = city.id == selectedCityId;
                          return _CityCard(
                            city: city,
                            isSelected: isSelected,
                            onTap: () => _onCityTap(city),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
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
    final plate = city.plateLabel;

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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: active
                    ? theme.colorScheme.primaryContainer
                    : theme.colorScheme.surfaceContainerHighest,
                child: plate.isNotEmpty
                    ? Text(
                        plate,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: active
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      )
                    : Icon(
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
                        Flexible(
                          child: Text(
                            city.name,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? theme.colorScheme.onSurface
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (!active)
                          StatusPill(
                            label: AppStrings.comingSoon,
                            backgroundColor:
                                theme.colorScheme.surfaceContainerHighest,
                            foregroundColor:
                                theme.colorScheme.onSurfaceVariant,
                          ),
                      ],
                    ),
                    if (city.districts.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${city.districts.length} ilçe • ${city.districts.take(4).join(', ')}${city.districts.length > 4 ? '...' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                isSelected
                    ? Icons.check_circle_rounded
                    : (active
                        ? Icons.chevron_right_rounded
                        : Icons.lock_clock_outlined),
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
