import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_mode_provider.dart';
import '../../../app/theme.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/constants/business_categories.dart';
import '../../../core/utils/date_formatters.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/post_badges.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../profile/presentation/profile_providers.dart';
import '../domain/business.dart';
import '../domain/business_post.dart';
import '../domain/community_member.dart';
import '../domain/event_rsvp.dart';
import 'business_providers.dart';
import 'post_editor_screen.dart';

/// Locale Topluluk modundaki "Topluluğum" yönetim ekranı:
/// - Topluluk kimliği, önizleme ve profil düzenleme
/// - Profil doluluk ve kalite skoru
/// - Topluluk üyeleri, katılım kuralı ve onay talepleri yönetimi
/// - Hızlı paylaşım şablonları (Etkinlik / Duyuru)
/// - Toplam performans, etkileşim kanalı dağılımı ve en çok ilgi gören paylaşım
/// - Arayüz geçişleri (Locale Bireysel / Locale Yönetici)
class BusinessStoreScreen extends ConsumerWidget {
  const BusinessStoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessAsync = ref.watch(myBusinessProvider);
    final postsAsync = ref.watch(myBusinessPostsProvider);
    final profileAsync = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Topluluğum')),
      body: businessAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorStateView(
          onRetry: () {
            ref.invalidate(myBusinessProvider);
            ref.invalidate(myBusinessPostsProvider);
            ref.invalidate(myBusinessMembersProvider);
          },
        ),
        data: (business) {
          if (business == null) {
            return const SizedBox.shrink();
          }

          final posts = postsAsync.asData?.value ?? const <BusinessPost>[];
          final activeCount = posts.where((p) => p.isCurrentlyActive).length;
          final totalViews =
              posts.fold<int>(0, (sum, p) => sum + p.viewCount);
          final totalWhatsapp =
              posts.fold<int>(0, (sum, p) => sum + p.whatsappClickCount);
          final totalCalls =
              posts.fold<int>(0, (sum, p) => sum + p.callClickCount);
          final totalDirections =
              posts.fold<int>(0, (sum, p) => sum + p.directionsClickCount);
          final totalShares =
              posts.fold<int>(0, (sum, p) => sum + p.shareCount);
          final totalActions =
              totalWhatsapp + totalCalls + totalDirections + totalShares;

          BusinessPost? topPost;
          for (final p in posts) {
            if (topPost == null ||
                (p.totalActionClicks * 5 + p.viewCount) >
                    (topPost.totalActionClicks * 5 + topPost.viewCount)) {
              topPost = p;
            }
          }

          final theme = Theme.of(context);
          final isAdmin = profileAsync.asData?.value?.isAdmin ?? false;

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(myBusinessProvider);
              ref.invalidate(myBusinessPostsProvider);
              ref.invalidate(myBusinessMembersProvider);
              await ref.read(myBusinessPostsProvider.future);
            },
            child: ResponsiveCenter(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                children: [
                  // 1. Topluluk Kimlik Kartı
                  Card(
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
                                radius: 28,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      business.name,
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        StatusPill(
                                          label: business.categoryEnum.label,
                                          icon: business.categoryEnum.icon,
                                          backgroundColor: theme
                                              .colorScheme.primaryContainer,
                                          foregroundColor:
                                              theme.colorScheme.primary,
                                        ),
                                        const StatusPill(
                                          label: 'Onaylı',
                                          icon: Icons.verified_rounded,
                                          backgroundColor: Color(0xFFE7F6EC),
                                          foregroundColor: Color(0xFF0F7A43),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      context.push('/business/${business.id}'),
                                  icon: const Icon(
                                    Icons.visibility_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Üye Gözü'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () =>
                                      context.push('/business-apply?edit=1'),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Profili Düzenle'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. Profil Kalite & Doluluk Skoru
                  const SizedBox(height: 16),
                  _ProfileCompletenessCard(
                    business: business,
                    onEdit: () => context.push('/business-apply?edit=1'),
                  ),

                  // 2.5 Topluluk Üyeleri, Katılım Kuralı & Onay Talepleri
                  const SizedBox(height: 14),
                  _CommunityMembershipManagementCard(business: business),

                  // 3. Hızlı Paylaşım Şablonları
                  const SizedBox(height: 18),
                  Text(
                    'Hızlı Paylaşım',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (int i = 0;
                          i < PostType.activeUiTypes.length;
                          i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _QuickTemplateTile(
                            type: PostType.activeUiTypes[i],
                            onTap: () => context.push(
                              '/post-editor',
                              extra: PostEditorArgs(
                                initialType: PostType.activeUiTypes[i],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  // 4. Performans & İletişim Kanalı Dağılımı
                  const SizedBox(height: 20),
                  Text(
                    'Performans ve İletişim Kanalları',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.campaign_outlined,
                                  label: 'Aktif / Toplam',
                                  value: '$activeCount / ${posts.length}',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.visibility_outlined,
                                  label: 'Toplam Görünme',
                                  value: '$totalViews',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.touch_app_outlined,
                                  label: 'Toplam İletişim',
                                  value: '$totalActions',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _StatTile(
                                  icon: Icons.trending_up_rounded,
                                  label: 'Dönüşüm Oranı',
                                  value: totalViews > 0
                                      ? '%${(totalActions / totalViews * 100).toStringAsFixed(1)}'
                                      : '%0,0',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _ChannelBreakdownBar(
                            whatsapp: totalWhatsapp,
                            calls: totalCalls,
                            directions: totalDirections,
                            shares: totalShares,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 5. En Çok İlgi Gören İlan
                  if (topPost != null) ...[
                    const SizedBox(height: 14),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFFCF1DA),
                          child: const Icon(
                            Icons.emoji_events_outlined,
                            color: Color(0xFFB56E08),
                          ),
                        ),
                        title: Text(
                          'En Çok İlgi Gören Paylaşımın',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${topPost.title}\n${topPost.viewCount} görünme • ${topPost.totalActionClicks} iletişim',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: topPost.isCurrentlyActive
                            ? () => context.push('/post/${topPost!.id}')
                            : null,
                      ),
                    ),
                  ],

                  // 6. Arayüz Geçişleri
                  const SizedBox(height: 22),
                  Text(
                    'Arayüz Geçişi',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    color: const Color(0xFFFAF7F2),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: ClipOval(
                        child: Image.asset(
                          'assets/icon/locale_logo.png',
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                        ),
                      ),
                      title: const Text(
                        'Locale Bireysel\'e Geç',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: const Text(
                        'Şehirdeki etkinlikleri, duyuruları ve toplulukları keşfet',
                      ),
                      trailing: const Icon(Icons.swap_horiz_rounded),
                      onTap: () => ref
                          .read(selectedAppModeProvider.notifier)
                          .switchToIndividual(),
                    ),
                  ),

                  if (isAdmin) ...[
                    const SizedBox(height: 10),
                    Card(
                      color: AppTheme.adminNavyDark,
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFF28357A),
                          child: Icon(
                            Icons.admin_panel_settings_outlined,
                            color: Colors.white,
                          ),
                        ),
                        title: const Text(
                          'Locale Yönetici\'ye Geç',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        subtitle: const Text(
                          'Genel veriler, moderasyon ve şehir yönetimi',
                          style: TextStyle(color: Colors.white70),
                        ),
                        trailing: const Icon(
                          Icons.swap_horiz_rounded,
                          color: Colors.white,
                        ),
                        onTap: () => ref
                            .read(selectedAppModeProvider.notifier)
                            .switchToAdmin(),
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await ref
                          .read(selectedAppModeProvider.notifier)
                          .switchToIndividual();
                      await ref.read(profileRepositoryProvider).signOut();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Çıkış yapıldı.')),
                      );
                    },
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text(AppStrings.signOut),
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

class _ProfileCompletenessCard extends StatelessWidget {
  const _ProfileCompletenessCard({
    required this.business,
    required this.onEdit,
  });

  final Business business;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final checks = <({String label, bool done})>[
      (label: 'Logo', done: (business.logoUrl ?? '').isNotEmpty),
      (label: 'WhatsApp', done: (business.whatsappPhone ?? '').isNotEmpty),
      (label: 'Harita Linki', done: (business.mapsUrl ?? '').isNotEmpty),
      (label: 'Instagram', done: (business.instagramHandle ?? '').isNotEmpty),
      (label: 'Açık Adres', done: (business.address ?? '').isNotEmpty),
      (label: 'Kısa Tanıtım', done: business.description.trim().isNotEmpty),
    ];

    final completed = checks.where((c) => c.done).length;
    final ratio = completed / checks.length;
    final percent = (ratio * 100).round();
    final missing = checks.where((c) => !c.done).toList();
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Profil Gücü',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                StatusPill(
                  label: '%$percent',
                  backgroundColor: percent == 100
                      ? const Color(0xFFE7F6EC)
                      : theme.colorScheme.primaryContainer,
                  foregroundColor: percent == 100
                      ? const Color(0xFF0F7A43)
                      : theme.colorScheme.primary,
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                backgroundColor: AppTheme.businessSurface,
                color: percent == 100
                    ? const Color(0xFF0F7A43)
                    : theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 10),
            if (missing.isEmpty)
              Text(
                'Harika! Topluluk profilin eksiksiz, üyeler sana tüm kanallardan ulaşabiliyor.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF0F7A43),
                  fontWeight: FontWeight.w600,
                ),
              )
            else ...[
              Text(
                'Eksik bilgileri tamamlarsan ilan tıklamaların artar:',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in missing)
                    ActionChip(
                      avatar: const Icon(Icons.add_rounded, size: 16),
                      label: Text('${m.label} ekle'),
                      onPressed: onEdit,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuickTemplateTile extends StatelessWidget {
  const _QuickTemplateTile({
    required this.type,
    required this.onTap,
  });

  final PostType type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentForPostType(type);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: accent.withValues(alpha: 0.12),
                child: Icon(type.icon, color: accent, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                type.singularLabel,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChannelBreakdownBar extends StatelessWidget {
  const _ChannelBreakdownBar({
    required this.whatsapp,
    required this.calls,
    required this.directions,
    required this.shares,
  });

  final int whatsapp;
  final int calls;
  final int directions;
  final int shares;

  @override
  Widget build(BuildContext context) {
    final total = whatsapp + calls + directions + shares;
    final items = [
      (label: 'WhatsApp', count: whatsapp, color: const Color(0xFF15803D)),
      (label: 'Arama', count: calls, color: const Color(0xFF2563EB)),
      (label: 'Yol Tarifi', count: directions, color: const Color(0xFFD97706)),
      (label: 'Paylaşım', count: shares, color: const Color(0xFF7C3AED)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (total > 0)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  for (final it in items)
                    if (it.count > 0)
                      Expanded(
                        flex: it.count,
                        child: Container(color: it.color),
                      ),
                ],
              ),
            ),
          )
        else
          Container(
            height: 10,
            decoration: BoxDecoration(
              color: AppTheme.businessSurface,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final it in items)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: it.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${it.label}: ${it.count}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.businessSurface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Topluluk yöneticisinin katılım kuralını (Açık / Onaylı) anında değiştirebildiği
/// ve bekleyen katılım talepleri ile aktif üyeleri yönetebildiği kart.
class _CommunityMembershipManagementCard extends ConsumerStatefulWidget {
  const _CommunityMembershipManagementCard({required this.business});

  final Business business;

  @override
  ConsumerState<_CommunityMembershipManagementCard> createState() =>
      _CommunityMembershipManagementCardState();
}

class _CommunityMembershipManagementCardState
    extends ConsumerState<_CommunityMembershipManagementCard> {
  bool _updatingMode = false;

  Future<void> _setMode(MembershipMode mode) async {
    if (_updatingMode || mode == widget.business.membershipModeEnum) return;
    setState(() => _updatingMode = true);
    try {
      await ref
          .read(communityMembershipRepositoryProvider)
          .updateMembershipMode(businessId: widget.business.id, mode: mode);
      ref.invalidate(myBusinessProvider);
      ref.invalidate(businessByIdProvider(widget.business.id));
      ref.invalidate(approvedBusinessesByCityProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mode == MembershipMode.approval
                ? 'Katılım kuralı "Yönetici Onaylı" olarak güncellendi.'
                : 'Katılım kuralı "Açık Katılım" olarak güncellendi.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ayar güncellenemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _updatingMode = false);
    }
  }

  void _openManagerSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CommunityMembersManagerSheet(business: widget.business),
    );
  }

  Future<void> _openChatLinkEditor(CommunityChatLink? current) async {
    final urlCtrl = TextEditingController(text: current?.url ?? '');
    final labelCtrl = TextEditingController(text: current?.label ?? '');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sohbet Grubu Linki'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bu davet linki yalnızca onaylı topluluk üyelerine gösterilir. Boş bırakıp kaydedersen kaldırılır.',
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: urlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'WhatsApp / Telegram / Discord Linki',
                    hintText: 'https://chat.whatsapp.com/...',
                    prefixIcon: Icon(Icons.link_rounded),
                  ),
                  validator: CommunityChatLink.validateInviteUrl,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: labelCtrl,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Grup Adı (İsteğe Bağlı)',
                    hintText: 'Örn. Pilates Grubu WhatsApp',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (current?.hasLink == true)
            TextButton(
              onPressed: () {
                urlCtrl.clear();
                labelCtrl.clear();
                Navigator.of(ctx).pop(true);
              },
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error,
              ),
              child: const Text('Kaldır'),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    final nextUrl = urlCtrl.text.trim();
    final nextLabel = labelCtrl.text.trim();
    urlCtrl.dispose();
    labelCtrl.dispose();

    if (saved != true || !mounted) return;
    try {
      await ref.read(communityMembershipRepositoryProvider).upsertCommunityChatLink(
            businessId: widget.business.id,
            url: nextUrl.isEmpty ? null : nextUrl,
            label: nextLabel.isEmpty ? null : nextLabel,
          );
      ref.invalidate(communityChatLinkProvider(widget.business.id));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextUrl.isEmpty
                ? 'Sohbet grubu linki kaldırıldı.'
                : 'Sohbet grubu linki güncellendi. Yalnızca aktif üyeler görebilir.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Link kaydedilemedi: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final members =
        ref.watch(myBusinessMembersProvider).asData?.value ??
            const <CommunityMember>[];
    final chatLink = ref
        .watch(communityChatLinkProvider(widget.business.id))
        .asData
        ?.value;
    final activeCount = members.where((m) => m.isActive).length;
    final pendingCount = members.where((m) => m.isPending).length;
    final mode = widget.business.membershipModeEnum;
    final theme = Theme.of(context);

    return Card(
      color: const Color(0xFFF0F9FF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: AppTheme.announcementAccent.withValues(alpha: 0.35),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.announcementAccent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.groups_2_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Topluluk Üyeleri & Talepler',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          StatusPill(
                            label: '$activeCount aktif üye',
                            backgroundColor: Colors.white,
                            foregroundColor: AppTheme.announcementAccent,
                          ),
                          if (pendingCount > 0)
                            StatusPill(
                              label: '$pendingCount onay bekliyor',
                              icon: Icons.hourglass_top_rounded,
                              backgroundColor: const Color(0xFFFCF1DA),
                              foregroundColor: const Color(0xFF9A6406),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<MembershipMode>(
                segments: [
                  for (final m in MembershipMode.values)
                    ButtonSegment<MembershipMode>(
                      value: m,
                      icon: Icon(m.icon, size: 15),
                      label: Text(m.label),
                    ),
                ],
                selected: {mode},
                onSelectionChanged: _updatingMode
                    ? null
                    : (selection) => _setMode(selection.first),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              mode.description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: _openManagerSheet,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.announcementAccent,
                  minimumSize: const Size(0, 42),
                ),
                icon: const Icon(Icons.manage_accounts_outlined, size: 18),
                label: Text(
                  pendingCount > 0
                      ? 'Bekleyen Talepleri & Üyeleri Yönet ($pendingCount)'
                      : 'Üye Listesini Yönet',
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _openChatLinkEditor(chatLink),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: chatLink?.hasLink == true
                      ? const Color(0xFF0F7A43)
                      : AppTheme.announcementAccent,
                  side: BorderSide(
                    color: (chatLink?.hasLink == true
                            ? const Color(0xFF0F7A43)
                            : AppTheme.announcementAccent)
                        .withValues(alpha: 0.4),
                  ),
                  minimumSize: const Size(0, 42),
                ),
                icon: Icon(
                  chatLink?.hasLink == true
                      ? Icons.forum_rounded
                      : Icons.add_link_rounded,
                  size: 18,
                ),
                label: Text(
                  chatLink?.hasLink == true
                      ? 'Sohbet Grubu Bağlı (${chatLink!.platformName}) • Düzenle'
                      : 'Sohbet Grubu Linki Ekle (Sadece Üyelere)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommunityMembersManagerSheet extends ConsumerStatefulWidget {
  const _CommunityMembersManagerSheet({required this.business});

  final Business business;

  @override
  ConsumerState<_CommunityMembersManagerSheet> createState() =>
      _CommunityMembersManagerSheetState();
}

class _CommunityMembersManagerSheetState
    extends ConsumerState<_CommunityMembersManagerSheet> {
  final Set<String> _busyUserIds = <String>{};

  Future<void> _approve(CommunityMember member) async {
    if (_busyUserIds.contains(member.userId)) return;
    setState(() => _busyUserIds.add(member.userId));
    try {
      await ref.read(communityMembershipRepositoryProvider).approveMember(
            businessId: widget.business.id,
            userId: member.userId,
          );
      ref.invalidate(myBusinessMembersProvider);
      ref.invalidate(businessMemberCountProvider(widget.business.id));
      ref.invalidate(cityBusinessMemberCountsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${member.fullName} topluluğa onaylandı.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Onaylanamadı: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyUserIds.remove(member.userId));
    }
  }

  Future<void> _reject(CommunityMember member) async {
    if (_busyUserIds.contains(member.userId)) return;
    setState(() => _busyUserIds.add(member.userId));
    try {
      await ref.read(communityMembershipRepositoryProvider).rejectRequest(
            businessId: widget.business.id,
            userId: member.userId,
          );
      ref.invalidate(myBusinessMembersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${member.fullName} talebi reddedildi.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reddedilemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyUserIds.remove(member.userId));
    }
  }

  Future<void> _remove(CommunityMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Üyeyi Çıkar'),
        content: Text(
          '${member.fullName} topluluktan çıkarılacak ve artık üyelere özel duyuruları göremeyecek. Devam edilsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Çıkar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyUserIds.add(member.userId));
    try {
      await ref.read(communityMembershipRepositoryProvider).removeMember(
            businessId: widget.business.id,
            userId: member.userId,
          );
      ref.invalidate(myBusinessMembersProvider);
      ref.invalidate(businessMemberCountProvider(widget.business.id));
      ref.invalidate(cityBusinessMemberCountsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${member.fullName} topluluktan çıkarıldı.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Çıkarılamadı: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyUserIds.remove(member.userId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(myBusinessMembersProvider);
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
            child: Row(
              children: [
                const Icon(
                  Icons.groups_2_outlined,
                  color: AppTheme.announcementAccent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${widget.business.name} — Üyeler',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Yenile',
                  onPressed: () => ref.invalidate(myBusinessMembersProvider),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: membersAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Üye listesi yüklenemedi: $e'),
              ),
              data: (members) {
                final pending = members.where((m) => m.isPending).toList();
                final active = members.where((m) => m.isActive).toList();

                if (pending.isEmpty && active.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.group_add_outlined,
                          size: 44,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Henüz üye veya katılım talebi yok',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Kullanıcılar Duyurular > Kayıtlı Topluluklar ekranından veya profilinden topluluğuna katılabilir.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  shrinkWrap: true,
                  children: [
                    if (pending.isNotEmpty) ...[
                      Text(
                        'Onay Bekleyen Talepler (${pending.length})',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF9A6406),
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final m in pending) ...[
                        Card(
                          color: const Color(0xFFFFFBEB),
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 18,
                                      backgroundColor: const Color(0xFFFCF1DA),
                                      child: Text(
                                        m.fullName.characters.first
                                            .toUpperCase(),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF9A6406),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            m.fullName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            '${m.email ?? ''} • ${DateFormatters.formatDate(m.joinedAt)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme
                                                  .colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed:
                                            _busyUserIds.contains(m.userId)
                                                ? null
                                                : () => _reject(m),
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 38),
                                          foregroundColor:
                                              theme.colorScheme.error,
                                        ),
                                        child: const Text('Reddet'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: FilledButton(
                                        onPressed:
                                            _busyUserIds.contains(m.userId)
                                                ? null
                                                : () => _approve(m),
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(0, 38),
                                          backgroundColor:
                                              const Color(0xFF0F7A43),
                                          foregroundColor: Colors.white,
                                        ),
                                        child: const Text('Onayla'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                    ],
                    Text(
                      'Aktif Üyeler (${active.length})',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (active.isEmpty)
                      Text(
                        'Henüz onaylı aktif üye bulunmuyor.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      )
                    else
                      for (final m in active)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppTheme.announcementAccent
                                  .withValues(alpha: 0.14),
                              child: Text(
                                m.fullName.characters.first.toUpperCase(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.announcementAccent,
                                ),
                              ),
                            ),
                            title: Text(
                              m.fullName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              'Katılım: ${DateFormatters.formatDate(m.joinedAt)}',
                            ),
                            trailing: IconButton(
                              tooltip: 'Üyeyi çıkar',
                              onPressed: _busyUserIds.contains(m.userId)
                                  ? null
                                  : () => _remove(m),
                              icon: Icon(
                                Icons.person_remove_outlined,
                                color: theme.colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

