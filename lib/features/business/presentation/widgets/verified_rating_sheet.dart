import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme.dart';
import '../../../../core/supabase/supabase_provider.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../../core/widgets/post_badges.dart';
import '../../../feed/presentation/location_providers.dart';
import '../../../profile/presentation/auth_sheet.dart';
import '../../domain/business.dart';
import '../../domain/business_review.dart';
import '../business_providers.dart';

/// Fiziksel mekân doğrulaması için izin verilen azami GPS uzaklığı (kapalı alan sapması dahil).
const double kVerifiedCheckinMaxMeters = 200.0;

/// Okutulan veya linkten açılan işletme QR'ı için uçtan uca doğrulama akışı:
/// 1. Oturum kontrolü (giriş yoksa giriş penceresi)
/// 2. İşletme sahibi kendi işletmesini puanlayamaz kontrolü
/// 3. İşletmenin kesin koordinatı varsa GPS <= 200 m kontrolü
/// 4. 5 saniyelik Yıldız + Hızlı Etiket puanlama alt penceresi
Future<bool> runVerifiedQrCheckin({
  required BuildContext context,
  required WidgetRef ref,
  required Business business,
  required String qrToken,
}) async {
  final user = ref.read(currentAuthUserProvider);
  if (user == null) {
    await showAuthSheet(
      context,
      message: 'Mekânı doğrulayıp puanlamak için önce giriş yapmalısın.',
    );
    return false;
  }

  if (business.ownerUserId == user.id) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kendi işletmene puan veremezsin.'),
        ),
      );
    }
    return false;
  }

  // İşletmenin kesin koordinatı (harita URL veya bilinen mekân) varsa GPS yakınlığını doğrula.
  final exactPoint = GeoUtils.parseCoordinatesFromUrl(business.mapsUrl) ??
      (business.cityId == 'canakkale'
          ? () {
              final resolved = GeoUtils.resolveKnownCanakkaleLocation(
                businessName: business.name,
                address: business.address,
                district: business.district,
              );
              return (resolved != null && resolved.isExact)
                  ? resolved.point
                  : null;
            }()
          : null);

  var verifiedVia = 'qr_only';

  if (exactPoint != null) {
    final locResult =
        await ref.read(userLocationProvider.notifier).requestCurrentLocation();
    if (!context.mounted) return false;

    if (locResult != LocationRequestResult.granted) {
      final msg = switch (locResult) {
        LocationRequestResult.serviceDisabled =>
          'Fiziksel ziyaret doğrulaması için telefon konum servisini açmalısın.',
        LocationRequestResult.permissionDeniedForever =>
          'Konum izni kalıcı olarak kapalı. Ayarlardan Locale için konum izni verip tekrar dene.',
        _ =>
          'Bu işletmeyi puanlamak için konum izni vererek mekânda olduğunu doğrulamalısın.',
      };
      await _showCheckinBlockedDialog(
        context,
        title: 'Konum Doğrulaması Gerekli',
        body: msg,
      );
      return false;
    }

    final userLoc = ref.read(userLocationProvider);
    if (userLoc == null) return false;

    final straightMeters = GeoUtils.distanceMeters(userLoc, exactPoint);
    if (straightMeters > kVerifiedCheckinMaxMeters) {
      final distText = GeoUtils.formatDistance(straightMeters);
      await _showCheckinBlockedDialog(
        context,
        title: 'Mekânda Değilsin',
        body:
            'Locale yalnızca fiziksel olarak bulunduğun işletmeleri puanlamana izin verir.\n\n'
            '${business.name} konumuna uzaklığın yaklaşık $distText '
            '(en fazla ${kVerifiedCheckinMaxMeters.round()} m içinde olmalısın).',
      );
      return false;
    }

    verifiedVia = 'qr_gps';
  }

  if (!context.mounted) return false;

  final existingSummary =
      ref.read(businessRatingSummaryProvider(business.id)).asData?.value;

  final submitted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _VerifiedRatingSheet(
      business: business,
      qrToken: qrToken,
      verifiedVia: verifiedVia,
      initialRating: existingSummary?.myRating ?? 0,
      initialTags: existingSummary?.myTags ?? const [],
    ),
  );

  if (submitted == true) {
    ref.invalidate(businessRatingSummaryProvider(business.id));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${business.name} için doğrulanmış puanın kaydedildi!'),
        ),
      );
    }
    return true;
  }
  return false;
}

Future<void> _showCheckinBlockedDialog(
  BuildContext context, {
  required String title,
  required String body,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(
        Icons.location_off_outlined,
        color: AppTheme.brandCrimson,
        size: 32,
      ),
      title: Text(title),
      content: Text(body),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Tamam'),
        ),
      ],
    ),
  );
}

class _VerifiedRatingSheet extends ConsumerStatefulWidget {
  const _VerifiedRatingSheet({
    required this.business,
    required this.qrToken,
    required this.verifiedVia,
    required this.initialRating,
    required this.initialTags,
  });

  final Business business;
  final String qrToken;
  final String verifiedVia;
  final int initialRating;
  final List<ReviewTag> initialTags;

  @override
  ConsumerState<_VerifiedRatingSheet> createState() =>
      _VerifiedRatingSheetState();
}

class _VerifiedRatingSheetState extends ConsumerState<_VerifiedRatingSheet> {
  late int _rating;
  late Set<ReviewTag> _selectedTags;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _rating = widget.initialRating;
    _selectedTags = widget.initialTags.toSet();
  }

  String get _ratingLabel => switch (_rating) {
        1 => 'Geliştirilmeli',
        2 => 'Ortalama Altı',
        3 => 'İyi',
        4 => 'Çok İyi',
        5 => 'Harika!',
        _ => 'Yıldız seçerek puanla',
      };

  void _toggleTag(ReviewTag tag) {
    setState(() {
      if (_selectedTags.contains(tag)) {
        _selectedTags.remove(tag);
      } else if (_selectedTags.length < 3) {
        _selectedTags.add(tag);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('En fazla 3 etiket seçebilirsin.')),
        );
      }
    });
  }

  Future<void> _submit() async {
    if (_rating < 1 || _rating > 5 || _submitting) return;
    setState(() => _submitting = true);
    try {
      final repo = ref.read(businessReviewRepositoryProvider);
      await repo.submitVerifiedReview(
        businessId: widget.business.id,
        qrToken: widget.qrToken,
        rating: _rating,
        tags: _selectedTags.toList(),
        verifiedVia: widget.verifiedVia,
      );
      // QR ile doğrulanan her ziyaret işletme sayacına da işlenir (sessizce).
      try {
        await repo.recordCheckin(
          businessId: widget.business.id,
          qrToken: widget.qrToken,
          verifiedVia: widget.verifiedVia,
        );
      } catch (_) {}
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Puan kaydedilemedi: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUpdate = widget.initialRating > 0;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: StatusPill(
                label: widget.verifiedVia == 'qr_gps'
                    ? 'QR + Konum Doğrulandı'
                    : 'QR Ziyareti Doğrulandı',
                icon: Icons.verified_rounded,
                backgroundColor: const Color(0xFFE7F6EC),
                foregroundColor: const Color(0xFF0F7A43),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.business.name,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${widget.business.categoryEnum.label} • ${widget.business.district}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),

            // 1-5 Yıldız Seçici
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (int i = 1; i <= 5; i++)
                  IconButton(
                    iconSize: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    onPressed: _submitting
                        ? null
                        : () => setState(() => _rating = i),
                    icon: Icon(
                      i <= _rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: i <= _rating
                          ? const Color(0xFFE09F1F)
                          : const Color(0xFFCBD4DF),
                    ),
                  ),
              ],
            ),
            Text(
              _ratingLabel,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: _rating > 0
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),

            // İsteğe Bağlı Hızlı Etiketler (Max 3)
            Text(
              'Öne çıkan özellikler (isteğe bağlı, en fazla 3)',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in ReviewTag.values)
                  FilterChip(
                    avatar: Icon(tag.icon, size: 16),
                    label: Text(tag.label),
                    selected: _selectedTags.contains(tag),
                    onSelected: _submitting ? null : (_) => _toggleTag(tag),
                  ),
              ],
            ),
            const SizedBox(height: 22),

            FilledButton(
              onPressed: (_rating > 0 && !_submitting) ? _submit : null,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Text(isUpdate ? 'Puanımı Güncelle' : 'Doğrulanmış Puanı Gönder'),
            ),
          ],
        ),
      ),
    );
  }
}
