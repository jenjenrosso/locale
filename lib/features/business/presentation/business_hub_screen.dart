import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../profile/presentation/auth_sheet.dart';
import '../domain/business.dart';
import 'business_dashboard_screen.dart';
import 'business_providers.dart';

/// Alt menü Sekme 3: Kullanıcının durumuna göre akıllı Kurumsal / İşletme merkezi.
/// - Onaylı işletmesi varsa doğrudan İşletme Paneli açılır.
/// - Bekleyen/reddedilen başvurusu varsa durum kartı gösterilir.
/// - Misafir veya henüz başvurmamış kullanıcıya kurumsal tanıtım ve başvuru akışı sunulur.
class BusinessHubScreen extends ConsumerWidget {
  const BusinessHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentAuthUserProvider);
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kurumsal')),
        body: ResponsiveCenter(
          child: _BusinessOnboardingView(
            isGuest: true,
            onPrimaryAction: () => showAuthSheet(
              context,
              message:
                  'Kurumsal hesap başvurusu yapmak için önce giriş yapmalısın.',
            ),
          ),
        ),
      );
    }

    final businessAsync = ref.watch(myBusinessProvider);
    return businessAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('İşletme')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('İşletme')),
        body: ErrorStateView(
          onRetry: () => ref.invalidate(myBusinessProvider),
        ),
      ),
      data: (business) {
        if (business != null && business.isApproved) {
          return const BusinessDashboardScreen();
        }

        return Scaffold(
          appBar: AppBar(title: const Text('Kurumsal')),
          body: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(myBusinessProvider);
              await ref.read(myBusinessProvider.future);
            },
            child: ResponsiveCenter(
              child: business == null
                  ? _BusinessOnboardingView(
                      isGuest: false,
                      onPrimaryAction: () => context.push('/business-apply'),
                    )
                  : _ApplicationStatusView(
                      business: business,
                      onOpenApplication: () => context.push('/business-apply'),
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _BusinessOnboardingView extends StatelessWidget {
  const _BusinessOnboardingView({
    required this.isGuest,
    required this.onPrimaryAction,
  });

  final bool isGuest;
  final VoidCallback onPrimaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.primary,
                      const Color(0xFF6B1217),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'assets/icon/locale_logo.png',
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'İşletmeni, kurumunu veya kulübünü şehrinde öne çıkar',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Kafe, restoran, mağaza, etkinlik mekânı, belediye veya üniversite kulübü — ücretsiz kurumsal hesapla hemen ilan yayınla.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const _BenefitRow(
                      icon: Icons.campaign_outlined,
                      title: 'Kampanya, Etkinlik ve İş İlanı',
                      subtitle:
                          'Fırsatlarını, konser/atölyelerini ve part-time iş ilanlarını saniyeler içinde paylaş.',
                    ),
                    const SizedBox(height: 14),
                    const _BenefitRow(
                      icon: Icons.chat_outlined,
                      title: 'Doğrudan İletişim',
                      subtitle:
                          'Müşteriler ve adaylar tek dokunuşla WhatsApp, Telefon veya Harita üzerinden sana ulaşsın.',
                    ),
                    const SizedBox(height: 14),
                    const _BenefitRow(
                      icon: Icons.insights_outlined,
                      title: 'Canlı Performans Takibi',
                      subtitle:
                          'Her ilanının kaç kişi tarafından görüntülendiğini ve kaç kez tıklandığını anlık gör.',
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: onPrimaryAction,
                        icon: Icon(
                          isGuest
                              ? Icons.login_rounded
                              : Icons.storefront_outlined,
                        ),
                        label: Text(
                          isGuest
                              ? 'Giriş Yap ve Başvur'
                              : AppStrings.applyBusinessCta,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Icon(icon, size: 20, color: theme.colorScheme.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ApplicationStatusView extends StatelessWidget {
  const _ApplicationStatusView({
    required this.business,
    required this.onOpenApplication,
  });

  final Business business;
  final VoidCallback onOpenApplication;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRejected = business.isRejected;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 36),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: isRejected
                      ? theme.colorScheme.errorContainer
                      : const Color(0xFFFFF4E5),
                  child: Icon(
                    isRejected
                        ? Icons.error_outline_rounded
                        : Icons.hourglass_top_rounded,
                    size: 32,
                    color: isRejected
                        ? theme.colorScheme.error
                        : const Color(0xFFB54708),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isRejected
                      ? 'Başvurunuz Güncelleme Bekliyor'
                      : 'Başvurunuz İncelemede',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isRejected
                      ? (business.rejectionReason ??
                          'Başvurunuzda eksik veya doğrulanamayan bilgi bulunuyor.')
                      : '"${business.name}" başvurunuz alındı. Onaylandığında bu sekmeden hemen ilan yayınlayabilirsiniz (genellikle 24 saat içinde).',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: isRejected
                      ? FilledButton.icon(
                          onPressed: onOpenApplication,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text(AppStrings.applicationRejectedCta),
                        )
                      : OutlinedButton.icon(
                          onPressed: onOpenApplication,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Başvuru Bilgilerini Düzenle'),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
