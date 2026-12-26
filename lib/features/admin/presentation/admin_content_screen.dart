import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/constants/business_categories.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../business/domain/business.dart';
import '../../cities/domain/city.dart';
import '../../cities/presentation/cities_providers.dart';
import '../../feed/domain/feed_post.dart';
import '../../feed/presentation/feed_providers.dart';
import 'admin_providers.dart';

/// Locale Yönetici (3. Arayüz) — Tüm Aktif Paylaşımlar ve Topluluklar Yönetimi.
class AdminContentScreen extends ConsumerWidget {
  const AdminContentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsCount = ref.watch(adminAllActivePostsProvider).asData?.value.length;
    final bizCount = ref.watch(adminAllBusinessesProvider).asData?.value.length;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('İçerikler & Topluluklar'),
          bottom: TabBar(
            tabs: [
              Tab(
                text: postsCount != null
                    ? 'Aktif Paylaşımlar ($postsCount)'
                    : 'Aktif Paylaşımlar',
              ),
              Tab(
                text: bizCount != null ? 'Topluluklar ($bizCount)' : 'Topluluklar',
              ),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _ActivePostsTab(),
            _BusinessesTab(),
          ],
        ),
      ),
    );
  }
}

enum _AdminPostFilter {
  all('Tümü'),
  event('Etkinlik'),
  announcement('Duyuru'),
  autoSynced('Otomatik');

  const _AdminPostFilter(this.label);
  final String label;
}

class _ActivePostsTab extends ConsumerStatefulWidget {
  const _ActivePostsTab();

  @override
  ConsumerState<_ActivePostsTab> createState() => _ActivePostsTabState();
}

class _ActivePostsTabState extends ConsumerState<_ActivePostsTab> {
  _AdminPostFilter _filter = _AdminPostFilter.all;
  String _query = '';

  bool _isAutoSynced(FeedPost post) {
    final src = (post.meta['source_url'] as String?)?.trim();
    return src != null && src.isNotEmpty;
  }

  List<FeedPost> _applyFilter(List<FeedPost> all) {
    final q = _query.trim().toLowerCase();
    return all.where((p) {
      final typeMatch = switch (_filter) {
        _AdminPostFilter.all => true,
        _AdminPostFilter.event => p.postType == PostType.event,
        _AdminPostFilter.announcement => p.postType == PostType.announcement,
        _AdminPostFilter.autoSynced => _isAutoSynced(p),
      };
      if (!typeMatch) return false;
      if (q.isEmpty) return true;
      return p.title.toLowerCase().contains(q) ||
          p.businessName.toLowerCase().contains(q) ||
          p.district.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _confirmRemove(FeedPost post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İlanı Yayından Kaldır'),
        content: Text(
          '"${post.title}" ilanı moderasyon nedeniyle yayından kaldırılacak ve '
          'kullanıcılara artık gösterilmeyecek. Devam edilsin mi?',
        ),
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
            child: const Text('Kaldır'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(adminRepositoryProvider).removePost(post.id);
      ref.invalidate(adminAllActivePostsProvider);
      ref.invalidate(adminOverviewProvider);
      ref.invalidate(feedListProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İlan yayından kaldırıldı.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kaldırılamadı: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final postsAsync = ref.watch(adminAllActivePostsProvider);

    return postsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => ErrorStateView(
        onRetry: () => ref.invalidate(adminAllActivePostsProvider),
      ),
      data: (allPosts) {
        final filtered = _applyFilter(allPosts);
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminAllActivePostsProvider);
            await ref.read(adminAllActivePostsProvider.future);
          },
          child: ResponsiveCenter(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'İlan, kurum veya ilçe ara...',
                      isDense: true,
                    ),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: _AdminPostFilter.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final f = _AdminPostFilter.values[index];
                      return FilterChip(
                        label: Text(f.label),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: filtered.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 40),
                            EmptyStateView(
                              icon: Icons.filter_list_off_rounded,
                              title: 'Eşleşen aktif ilan yok',
                              subtitle:
                                  'Filtreyi değiştirerek diğer yayındaki ilanları görebilirsin.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final post = filtered[index];
                            return _AdminPostCard(
                              post: post,
                              isAutoSynced: _isAutoSynced(post),
                              onPreview: () =>
                                  context.push('/post/${post.id}'),
                              onRemove: () => _confirmRemove(post),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AdminPostCard extends StatelessWidget {
  const _AdminPostCard({
    required this.post,
    required this.isAutoSynced,
    required this.onPreview,
    required this.onRemove,
  });

  final FeedPost post;
  final bool isAutoSynced;
  final VoidCallback onPreview;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppTheme.accentForPostType(post.postType);
    final actions = post.whatsappClickCount +
        post.callClickCount +
        post.directionsClickCount +
        post.shareCount;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusPill(
                  label: post.postType.singularLabel,
                  icon: post.postType.icon,
                  backgroundColor: accent.withValues(alpha: 0.13),
                  foregroundColor: accent,
                ),
                if (isAutoSynced)
                  const StatusPill(
                    label: 'Otomatik',
                    icon: Icons.sync_rounded,
                    backgroundColor: Color(0xFFE7F5EE),
                    foregroundColor: AppTheme.jobAccent,
                  ),
                StatusPill(
                  label: DateFormatters.formatRemaining(post.expiresAt),
                  backgroundColor: theme.colorScheme.surfaceContainerHigh,
                  foregroundColor: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              post.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${post.businessName} • ${post.district} (${post.cityName})',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.visibility_outlined,
                  size: 15,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '${post.viewCount}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 14),
                Icon(
                  Icons.touch_app_outlined,
                  size: 15,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '$actions aksiyon',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: onPreview,
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Gör'),
                ),
                const SizedBox(width: 4),
                TextButton.icon(
                  onPressed: onRemove,
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 17),
                  label: const Text('Kaldır'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

enum _AdminBizFilter {
  all('Tümü'),
  approved('Onaylı'),
  pending('Bekliyor'),
  rejected('Reddedildi'),
  ghost('Hayalet');

  const _AdminBizFilter(this.label);
  final String label;
}

class _BusinessesTab extends ConsumerStatefulWidget {
  const _BusinessesTab();

  @override
  ConsumerState<_BusinessesTab> createState() => _BusinessesTabState();
}

class _BusinessesTabState extends ConsumerState<_BusinessesTab> {
  _AdminBizFilter _filter = _AdminBizFilter.all;

  List<Business> _applyFilter(List<Business> all) {
    return all.where((b) {
      return switch (_filter) {
        _AdminBizFilter.all => true,
        _AdminBizFilter.approved => b.isApproved,
        _AdminBizFilter.pending => b.isPending,
        _AdminBizFilter.rejected => b.isRejected,
        _AdminBizFilter.ghost => b.ownerUserId == null,
      };
    }).toList();
  }

  Future<void> _openCreateGhostDialog() async {
    final cities = ref.read(citiesListProvider).asData?.value ?? const <City>[];
    final created = await showDialog<Business>(
      context: context,
      builder: (context) => _CreateGhostBusinessDialog(cities: cities),
    );
    if (created == null || !mounted) return;
    ref.invalidate(adminAllBusinessesProvider);
    ref.invalidate(adminOverviewProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${created.name}" onaylı hayalet kurum olarak eklendi.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bizAsync = ref.watch(adminAllBusinessesProvider);

    return bizAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => ErrorStateView(
        onRetry: () => ref.invalidate(adminAllBusinessesProvider),
      ),
      data: (allBusinesses) {
        final filtered = _applyFilter(allBusinesses);
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminAllBusinessesProvider);
            await ref.read(adminAllBusinessesProvider.future);
          },
          child: ResponsiveCenter(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Kayıtlı tüm işletme ve kurumlar',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _openCreateGhostDialog,
                        icon: const Icon(Icons.add_business_outlined, size: 18),
                        label: const Text('Hayalet Kurum'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: _AdminBizFilter.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final f = _AdminBizFilter.values[index];
                      return FilterChip(
                        label: Text(f.label),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: filtered.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 40),
                            EmptyStateView(
                              icon: Icons.storefront_outlined,
                              title: 'Bu filtrede kurum yok',
                              subtitle:
                                  'Farklı bir durum seçebilir veya yeni hayalet kurum ekleyebilirsin.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final biz = filtered[index];
                            return _AdminBusinessCard(
                              business: biz,
                              onTap: biz.isApproved
                                  ? () => context.push('/business/${biz.id}')
                                  : null,
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AdminBusinessCard extends StatelessWidget {
  const _AdminBusinessCard({
    required this.business,
    required this.onTap,
  });

  final Business business;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isGhost = business.ownerUserId == null;

    final (statusLabel, statusBg, statusFg) = business.isApproved
        ? ('Onaylı', const Color(0xFFE7F5EE), AppTheme.jobAccent)
        : business.isPending
            ? ('Bekliyor', const Color(0xFFFCF1DA), const Color(0xFF9A6406))
            : (
                'Reddedildi',
                theme.colorScheme.errorContainer,
                theme.colorScheme.onErrorContainer,
              );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              BusinessAvatar(
                name: business.name,
                logoUrl: business.logoUrl,
                radius: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      business.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${business.categoryEnum.label} • ${business.district} (${business.cityId})',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        StatusPill(
                          label: statusLabel,
                          backgroundColor: statusBg,
                          foregroundColor: statusFg,
                        ),
                        StatusPill(
                          label: isGhost ? 'Hayalet Kurum' : 'Sahipli Hesap',
                          icon: isGhost
                              ? Icons.account_balance_outlined
                              : Icons.person_outline_rounded,
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHigh,
                          foregroundColor: theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateGhostBusinessDialog extends ConsumerStatefulWidget {
  const _CreateGhostBusinessDialog({required this.cities});

  final List<City> cities;

  @override
  ConsumerState<_CreateGhostBusinessDialog> createState() =>
      _CreateGhostBusinessDialogState();
}

class _CreateGhostBusinessDialogState
    extends ConsumerState<_CreateGhostBusinessDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _descController = TextEditingController();
  final _instagramController = TextEditingController();
  final _mapsController = TextEditingController();

  late String _cityId;
  late String _district;
  BusinessCategory _category = BusinessCategory.topluluk;
  bool _submitting = false;

  static const _fallbackDistricts = ['Merkez'];

  @override
  void initState() {
    super.initState();
    final selectedId = ref.read(selectedCityIdProvider);
    final selectedMatch =
        widget.cities.where((c) => c.id == selectedId).firstOrNull;
    final activeCity = selectedMatch ??
        widget.cities.where((c) => c.isActive).firstOrNull ??
        widget.cities.firstOrNull;
    _cityId = activeCity?.id ?? 'istanbul';
    final districts = _districtsForCity(_cityId);
    _district = districts.first;
  }

  List<String> _districtsForCity(String cityId) {
    for (final c in widget.cities) {
      if (c.id == cityId && c.districts.isNotEmpty) {
        return c.districts;
      }
    }
    return _fallbackDistricts;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _descController.dispose();
    _instagramController.dispose();
    _mapsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    try {
      final created =
          await ref.read(adminRepositoryProvider).createGhostBusiness(
                cityId: _cityId,
                district: _district,
                name: _nameController.text,
                category: _category,
                phone: _phoneController.text,
                description: _descController.text,
                instagramHandle: _instagramController.text,
                mapsUrl: _mapsController.text,
              );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Eklenemedi: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final districts = _districtsForCity(_cityId);
    final effectiveDistrict =
        districts.contains(_district) ? _district : districts.first;

    return AlertDialog(
      title: const Text('Hayalet Topluluk / Kurum Ekle'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Belediye, üniversite kulübü, kültür merkezi veya topluluk için doğrudan onaylı profil oluşturur.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameController,
                  enabled: !_submitting,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Topluluk / Kurum Adı *',
                    hintText: 'Örn. Şehir Kültür Merkezi',
                  ),
                  validator: (v) => Validators.requiredText(
                    v,
                    fieldName: 'Topluluk adı',
                    minLength: 2,
                    maxLength: 60,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<BusinessCategory>(
                  initialValue: BusinessCategory.activeCommunityCategories
                          .contains(_category)
                      ? _category
                      : BusinessCategory.topluluk,
                  decoration: const InputDecoration(labelText: 'Kategori *'),
                  items: [
                    for (final c in BusinessCategory.activeCommunityCategories)
                      DropdownMenuItem(value: c, child: Text(c.label)),
                  ],
                  onChanged: _submitting
                      ? null
                      : (v) {
                          if (v != null) setState(() => _category = v);
                        },
                ),
                const SizedBox(height: 10),
                if (widget.cities.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _cityId,
                    decoration: const InputDecoration(labelText: 'Şehir *'),
                    items: [
                      for (final c in widget.cities)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: _submitting
                        ? null
                        : (v) {
                            if (v == null) return;
                            setState(() {
                              _cityId = v;
                              _district = _districtsForCity(v).first;
                            });
                          },
                  ),
                  const SizedBox(height: 10),
                ],
                DropdownButtonFormField<String>(
                  key: ValueKey('ghost-district-$_cityId'),
                  initialValue: effectiveDistrict,
                  decoration: const InputDecoration(labelText: 'İlçe *'),
                  items: [
                    for (final d in districts)
                      DropdownMenuItem(value: d, child: Text(d)),
                  ],
                  onChanged: _submitting
                      ? null
                      : (v) {
                          if (v != null) setState(() => _district = v);
                        },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _phoneController,
                  enabled: !_submitting,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Resmî Telefon *',
                    hintText: 'Örn. 0286 217 10 00',
                  ),
                  validator: Validators.phone,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _descController,
                  enabled: !_submitting,
                  maxLines: 2,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Kısa Açıklama (isteğe bağlı)',
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _instagramController,
                  enabled: !_submitting,
                  decoration: const InputDecoration(
                    labelText: 'Instagram (isteğe bağlı)',
                    prefixText: '@',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _mapsController,
                  enabled: !_submitting,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Google Haritalar Linki (isteğe bağlı)',
                    hintText: 'https://maps.google.com/...',
                  ),
                  validator: Validators.optionalHttpUrl,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Kaydet ve Onayla'),
        ),
      ],
    );
  }
}
