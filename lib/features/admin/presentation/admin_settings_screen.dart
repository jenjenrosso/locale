import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../app/app_mode_provider.dart';
import '../../../app/theme.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/utils/geo_utils.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../business/presentation/business_providers.dart';
import '../../cities/domain/city.dart';
import '../../cities/presentation/cities_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import 'admin_providers.dart';

final _adminPackageInfoProvider = FutureProvider<PackageInfo>(
  (ref) => PackageInfo.fromPlatform(),
);

/// Locale Yönetici (3. Arayüz) — 81 İl Şehir Aktivasyonu, Arayüz Geçişi ve Oturum Ayarları.
class AdminSettingsScreen extends ConsumerStatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  ConsumerState<AdminSettingsScreen> createState() =>
      _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends ConsumerState<AdminSettingsScreen> {
  final Set<String> _updatingCities = <String>{};
  String _cityQuery = '';

  Future<void> _toggleCity(City city, bool nextActive) async {
    if (!nextActive) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${city.name} pasife alınsın mı?'),
          content: const Text(
            'Şehir pasife alındığında yeni kullanıcılar bu şehri seçemez ("Yakında" olarak görünür).',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(AppStrings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Pasife Al'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _updatingCities.add(city.id));
    try {
      await ref.read(adminRepositoryProvider).setCityActive(
            cityId: city.id,
            isActive: nextActive,
          );
      ref.invalidate(citiesListProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextActive
                ? '${city.name} aktif hale getirildi.'
                : '${city.name} pasife alındı.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Şehir güncellenemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _updatingCities.remove(city.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final citiesAsync = ref.watch(citiesListProvider);
    final profile = ref.watch(userProfileProvider).asData?.value;
    final user = ref.watch(currentAuthUserProvider);
    final myBusiness = ref.watch(myBusinessProvider).asData?.value;
    final packageInfo = ref.watch(_adminPackageInfoProvider).asData?.value;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Yönetim & Arayüzler')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(citiesListProvider);
          ref.invalidate(userProfileProvider);
          ref.invalidate(myBusinessProvider);
        },
        child: ResponsiveCenter(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
            children: [
              // 1. Arayüz Geçişleri
              Text(
                'Arayüz Geçişi',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Locale içindeki diğer çalışma arayüzlerine tek dokunuşla geç.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Card(
                color: AppTheme.brandCream,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF9E5E6),
                    child: const Icon(
                      Icons.explore_outlined,
                      color: AppTheme.brandCrimson,
                    ),
                  ),
                  title: const Text(
                    'Locale Bireysel\'e Geç',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text(
                    'Şehir keşif akışı, etkinlikler ve topluluk duyuruları',
                  ),
                  trailing: const Icon(Icons.swap_horiz_rounded),
                  onTap: () => ref
                      .read(selectedAppModeProvider.notifier)
                      .switchToIndividual(),
                ),
              ),
              if (myBusiness != null && myBusiness.isApproved) ...[
                const SizedBox(height: 10),
                Card(
                  color: AppTheme.businessSlateDark,
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: BusinessAvatar(
                      name: myBusiness.name,
                      logoUrl: myBusiness.logoUrl,
                      radius: 20,
                    ),
                    title: const Text(
                      'Locale Topluluk\'a Geç',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    subtitle: Text(
                      '${myBusiness.name} • Etkinlik, duyuru ve üye paneli',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    trailing: const Icon(
                      Icons.swap_horiz_rounded,
                      color: Colors.white,
                    ),
                    onTap: () => ref
                        .read(selectedAppModeProvider.notifier)
                        .switchToBusiness(),
                  ),
                ),
              ],

              // 2. Şehir Aktivasyonu (81 İl)
              const SizedBox(height: 22),
              Text(
                'Şehir Yönetimi (81 İl)',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Aktif şehirler keşif ekranında açılır; pasif şehirler "Yakında" rozetiyle görünür.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() => _cityQuery = v),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded, size: 20),
                  hintText: 'İl adı veya plaka kodu ara (örn. 17, İzmir)...',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              citiesAsync.when(
                loading: () => const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
                error: (_, _) => ErrorStateView(
                  onRetry: () => ref.invalidate(citiesListProvider),
                ),
                data: (cities) {
                  final q = GeoUtils.normalizeTr(_cityQuery.trim());
                  final filtered = q.isEmpty
                      ? cities
                      : cities.where((c) {
                          return GeoUtils.normalizeTr(c.name).contains(q) ||
                              c.plateLabel.contains(q) ||
                              (c.plateCode?.toString() == q);
                        }).toList();

                  if (filtered.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(
                          child: Text('Aramanızla eşleşen şehir bulunamadı.'),
                        ),
                      ),
                    );
                  }

                  return Card(
                    child: Column(
                      children: [
                        for (int i = 0; i < filtered.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          SwitchListTile(
                            secondary: CircleAvatar(
                              radius: 16,
                              backgroundColor: filtered[i].isActive
                                  ? theme.colorScheme.primaryContainer
                                  : theme.colorScheme.surfaceContainerHighest,
                              child: Text(
                                filtered[i].plateLabel.isNotEmpty
                                    ? filtered[i].plateLabel
                                    : filtered[i].name.substring(0, 1),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: filtered[i].isActive
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            title: Text(
                              filtered[i].name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${filtered[i].districts.length} ilçe • '
                              '${filtered[i].isActive ? 'Yayında' : 'Yakında (Pasif)'}',
                            ),
                            value: filtered[i].isActive,
                            onChanged: _updatingCities.contains(filtered[i].id)
                                ? null
                                : (val) => _toggleCity(filtered[i], val),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),

              // 3. Yönetici Oturum Bilgisi
              const SizedBox(height: 22),
              Text(
                'Yönetici Hesabı',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.adminNavyDark,
                        child: const Icon(
                          Icons.admin_panel_settings_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        profile?.fullName ?? 'Locale Yöneticisi',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(user?.email ?? ''),
                      trailing: const StatusPill(
                        label: 'Admin',
                        backgroundColor: Color(0xFFFCF1DA),
                        foregroundColor: Color(0xFF6E4704),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: const Text('Uygulama Sürümü'),
                      trailing: Text(
                        packageInfo != null
                            ? 'v${packageInfo.version} (${packageInfo.buildNumber})'
                            : 'v1.3.0',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () async {
                  await ref
                      .read(selectedAppModeProvider.notifier)
                      .switchToIndividual();
                  await ref.read(profileRepositoryProvider).signOut();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Oturum kapatıldı.')),
                  );
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text(AppStrings.signOut),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
