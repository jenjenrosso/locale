import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/constants/business_categories.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../cities/presentation/cities_providers.dart';
import '../../profile/presentation/auth_sheet.dart';
import '../domain/business.dart';
import 'business_providers.dart';

enum _DirectoryFilter {
  communities('Topluluk & Kulüpler'),
  mine('Üyeliklerim'),
  all('Tüm Kurumlar');

  const _DirectoryFilter(this.label);
  final String label;
}

/// Seçili şehirdeki kayıtlı toplulukları listeleyen, tek tıkla katılım veya
/// yönetici onaylı katılım talebi gönderilebilen dizin ekranı.
class CommunitiesDirectoryScreen extends ConsumerStatefulWidget {
  const CommunitiesDirectoryScreen({super.key, this.initialOnlyMine = false});

  final bool initialOnlyMine;

  @override
  ConsumerState<CommunitiesDirectoryScreen> createState() =>
      _CommunitiesDirectoryScreenState();
}

class _CommunitiesDirectoryScreenState
    extends ConsumerState<CommunitiesDirectoryScreen> {
  late _DirectoryFilter _filter;
  String _query = '';
  final Set<String> _busyBusinessIds = <String>{};

  @override
  void initState() {
    super.initState();
    _filter = widget.initialOnlyMine
        ? _DirectoryFilter.mine
        : _DirectoryFilter.communities;
  }

  Future<void> _handleJoinOrRequest(Business business) async {
    if (ref.read(currentAuthUserProvider) == null) {
      await showAuthSheet(
        context,
        message:
            'Topluluğa katılmak veya katılım talebi göndermek için önce giriş yapmalısın.',
      );
      return;
    }
    if (_busyBusinessIds.contains(business.id)) return;
    setState(() => _busyBusinessIds.add(business.id));

    try {
      final status = await ref
          .read(myCommunityMembershipsProvider.notifier)
          .join(business.id);
      if (!mounted) return;
      final msg = status == CommunityMembershipStatus.pending
          ? '"${business.name}" için katılım talebin gönderildi. Yönetici onayladığında üye olacaksın.'
          : '"${business.name}" topluluğuna katıldın! Artık üyelere özel duyuruları da görebilirsin.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İşlem başarısız: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyBusinessIds.remove(business.id));
    }
  }

  Future<void> _handleLeaveOrCancel(
    Business business,
    CommunityMembershipStatus currentStatus,
  ) async {
    final isPending = currentStatus == CommunityMembershipStatus.pending;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isPending ? 'Talebi İptal Et' : 'Topluluktan Ayrıl'),
        content: Text(
          isPending
              ? '"${business.name}" için gönderdiğin katılım talebini iptal etmek istiyor musun?'
              : '"${business.name}" topluluğundan ayrıldığında yalnızca üyelere özel duyuruları göremeyeceksin. Devam edilsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(isPending ? 'Talebi İptal Et' : 'Ayrıl'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyBusinessIds.add(business.id));
    try {
      await ref
          .read(myCommunityMembershipsProvider.notifier)
          .leave(business.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isPending
                ? 'Katılım talebin iptal edildi.'
                : '"${business.name}" topluluğundan ayrıldın.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İşlem başarısız: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyBusinessIds.remove(business.id));
    }
  }

  List<Business> _filterBusinesses(
    List<Business> all,
    Map<String, CommunityMembershipStatus> memberships,
  ) {
    final q = _query.trim().toLowerCase();
    return all.where((b) {
      final status = memberships[b.id] ?? CommunityMembershipStatus.none;
      final tabMatch = switch (_filter) {
        _DirectoryFilter.communities => b.categoryEnum.isCommunityLike,
        _DirectoryFilter.mine => status == CommunityMembershipStatus.active ||
            status == CommunityMembershipStatus.pending,
        _DirectoryFilter.all => true,
      };
      if (!tabMatch) return false;
      if (q.isEmpty) return true;
      return b.name.toLowerCase().contains(q) ||
          b.district.toLowerCase().contains(q) ||
          b.categoryEnum.label.toLowerCase().contains(q) ||
          b.description.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final businessesAsync = ref.watch(approvedBusinessesByCityProvider);
    final memberCounts =
        ref.watch(cityBusinessMemberCountsProvider).asData?.value ??
            const <String, int>{};
    final memberships =
        ref.watch(myCommunityMembershipsProvider).asData?.value ??
            const <String, CommunityMembershipStatus>{};
    final selectedCity = ref.watch(selectedCityProvider);
    final cityName = selectedCity?.name ?? 'Şehir';
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('$cityName Toplulukları'),
      ),
      body: businessesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorStateView(
          onRetry: () {
            ref.invalidate(approvedBusinessesByCityProvider);
            ref.invalidate(cityBusinessMemberCountsProvider);
            ref.invalidate(myCommunityMembershipsProvider);
          },
        ),
        data: (allBusinesses) {
          final filtered = _filterBusinesses(allBusinesses, memberships);
          final myActiveOrPendingCount = memberships.values
              .where(
                (s) =>
                    s == CommunityMembershipStatus.active ||
                    s == CommunityMembershipStatus.pending,
              )
              .length;

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(approvedBusinessesByCityProvider);
              ref.invalidate(cityBusinessMemberCountsProvider);
              ref.invalidate(myCommunityMembershipsProvider);
              await ref.read(approvedBusinessesByCityProvider.future);
            },
            child: ResponsiveCenter(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search_rounded, size: 20),
                        hintText: 'Topluluk, kulüp, spor veya ilçe ara...',
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: _DirectoryFilter.values.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final f = _DirectoryFilter.values[index];
                        final label = f == _DirectoryFilter.mine &&
                                myActiveOrPendingCount > 0
                            ? '${f.label} ($myActiveOrPendingCount)'
                            : f.label;
                        return ChoiceChip(
                          label: Text(label),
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
                            children: [
                              const SizedBox(height: 36),
                              if (_filter == _DirectoryFilter.mine)
                                EmptyStateView(
                                  icon: Icons.groups_2_outlined,
                                  title: 'Henüz bir topluluğa katılmadın',
                                  subtitle:
                                      'Şehirdeki topluluklara katılarak sadece üyelere açık duyuruları takip edebilirsin.',
                                  actionLabel: 'Toplulukları Keşfet',
                                  onAction: () => setState(
                                    () =>
                                        _filter = _DirectoryFilter.communities,
                                  ),
                                )
                              else if (_filter == _DirectoryFilter.communities &&
                                  allBusinesses.isNotEmpty)
                                EmptyStateView(
                                  icon: Icons.groups_2_outlined,
                                  title: 'Bu filtrede topluluk bulunamadı',
                                  subtitle:
                                      'Şehirdeki diğer onaylı kurum ve işletmelere de göz atabilirsin.',
                                  actionLabel: 'Tüm Kurumları Göster',
                                  onAction: () => setState(
                                    () => _filter = _DirectoryFilter.all,
                                  ),
                                )
                              else
                                EmptyStateView(
                                  icon: Icons.groups_2_outlined,
                                  title: 'Kayıtlı topluluk bulunmuyor',
                                  subtitle:
                                      'Kendi topluluğunu veya kulübünü kaydetmek için kurumsal başvuru yapabilirsin.',
                                  actionLabel: 'Topluluk Başvurusu Yap',
                                  onAction: () {
                                    if (ref.read(currentAuthUserProvider) ==
                                        null) {
                                      showAuthSheet(
                                        context,
                                        message:
                                            'Topluluk başvurusu için önce giriş yapmalısın.',
                                      );
                                      return;
                                    }
                                    context.push('/business-apply');
                                  },
                                ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final biz = filtered[index];
                              final status = memberships[biz.id] ??
                                  CommunityMembershipStatus.none;
                              final count = memberCounts[biz.id] ?? 0;
                              final busy = _busyBusinessIds.contains(biz.id);

                              return _CommunityDirectoryCard(
                                business: biz,
                                memberCount: count,
                                status: status,
                                isBusy: busy,
                                theme: theme,
                                onOpenProfile: () =>
                                    context.push('/business/${biz.id}'),
                                onJoin: () => _handleJoinOrRequest(biz),
                                onLeaveOrCancel: () =>
                                    _handleLeaveOrCancel(biz, status),
                              );
                            },
                          ),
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

class _CommunityDirectoryCard extends StatelessWidget {
  const _CommunityDirectoryCard({
    required this.business,
    required this.memberCount,
    required this.status,
    required this.isBusy,
    required this.theme,
    required this.onOpenProfile,
    required this.onJoin,
    required this.onLeaveOrCancel,
  });

  final Business business;
  final int memberCount;
  final CommunityMembershipStatus status;
  final bool isBusy;
  final ThemeData theme;
  final VoidCallback onOpenProfile;
  final VoidCallback onJoin;
  final VoidCallback onLeaveOrCancel;

  @override
  Widget build(BuildContext context) {
    final requiresApproval = business.requiresApprovalToJoin;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenProfile,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BusinessAvatar(
                    name: business.name,
                    logoUrl: business.logoUrl,
                    radius: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          business.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            StatusPill(
                              label: business.categoryEnum.label,
                              icon: business.categoryEnum.icon,
                              backgroundColor:
                                  AppTheme.announcementAccent.withValues(
                                alpha: 0.10,
                              ),
                              foregroundColor: AppTheme.announcementAccent,
                            ),
                            StatusPill(
                              label: business.district,
                              icon: Icons.place_outlined,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerHighest,
                              foregroundColor:
                                  theme.colorScheme.onSurfaceVariant,
                            ),
                            StatusPill(
                              label: '$memberCount üye',
                              icon: Icons.groups_outlined,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerLow,
                              foregroundColor: theme.colorScheme.onSurface,
                            ),
                            StatusPill(
                              label: requiresApproval
                                  ? 'Onaylı Katılım'
                                  : 'Açık Katılım',
                              icon: requiresApproval
                                  ? Icons.verified_user_outlined
                                  : Icons.lock_open_rounded,
                              backgroundColor: requiresApproval
                                  ? const Color(0xFFFCF1DA)
                                  : const Color(0xFFE7F6EC),
                              foregroundColor: requiresApproval
                                  ? const Color(0xFF9A6406)
                                  : const Color(0xFF0F7A43),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (business.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  business.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton(
                    onPressed: onOpenProfile,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: const Text('Profili Gör'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildActionButton(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton() {
    if (isBusy) {
      return const FilledButton(
        onPressed: null,
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(0, 40)),
        ),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    switch (status) {
      case CommunityMembershipStatus.active:
        return FilledButton.tonalIcon(
          onPressed: onLeaveOrCancel,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 40),
            backgroundColor: const Color(0xFFE7F6EC),
            foregroundColor: const Color(0xFF0F7A43),
          ),
          icon: const Icon(Icons.check_circle_rounded, size: 18),
          label: const Text('Üyesin'),
        );
      case CommunityMembershipStatus.pending:
        return OutlinedButton.icon(
          onPressed: onLeaveOrCancel,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 40),
            foregroundColor: const Color(0xFF9A6406),
            side: const BorderSide(color: Color(0xFFE8C170)),
          ),
          icon: const Icon(Icons.hourglass_top_rounded, size: 18),
          label: const Text('Onay Bekliyor'),
        );
      case CommunityMembershipStatus.removed:
        return const OutlinedButton(
          onPressed: null,
          style: ButtonStyle(
            minimumSize: WidgetStatePropertyAll(Size(0, 40)),
          ),
          child: Text('Katılım Kısıtlı'),
        );
      case CommunityMembershipStatus.none:
        return FilledButton.icon(
          onPressed: onJoin,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 40),
            backgroundColor: AppTheme.announcementAccent,
            foregroundColor: Colors.white,
          ),
          icon: Icon(
            business.requiresApprovalToJoin
                ? Icons.how_to_reg_outlined
                : Icons.group_add_outlined,
            size: 18,
          ),
          label: Text(
            business.requiresApprovalToJoin ? 'Katılım Talebi' : 'Katıl',
          ),
        );
    }
  }
}
