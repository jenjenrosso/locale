import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/error_state_view.dart';
import '../../../core/widgets/responsive_center.dart';
import '../data/business_review_repository.dart';
import '../domain/business.dart';
import 'business_providers.dart';

/// Locale Kurumsal — Çıktı alınıp kasaya/masaya asılabilecek bordo çerçeveli
/// sabit Locale QR Puanlama Afişi ekranı.
class BusinessQrPosterScreen extends ConsumerStatefulWidget {
  const BusinessQrPosterScreen({super.key});

  @override
  ConsumerState<BusinessQrPosterScreen> createState() =>
      _BusinessQrPosterScreenState();
}

class _BusinessQrPosterScreenState
    extends ConsumerState<BusinessQrPosterScreen> {
  final _posterKey = GlobalKey();
  bool _exporting = false;

  Future<void> _sharePosterPng(Business business) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final boundary =
          _posterKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Afiş görüntüsü hazırlanamadı.');
      }

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('PNG verisi oluşturulamadı.');
      }
      final pngBytes = byteData.buffer.asUint8List();

      if (kIsWeb) {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                pngBytes,
                name: 'locale-qr-${business.id.substring(0, 8)}.png',
                mimeType: 'image/png',
              ),
            ],
            text: '${business.name} — Locale Doğrulanmış QR Afişi',
          ),
        );
      } else {
        final dir = await getTemporaryDirectory();
        final file = File(
          '${dir.path}/locale_qr_${business.id.substring(0, 8)}.png',
        );
        await file.writeAsBytes(pngBytes, flush: true);
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: 'image/png')],
            subject: '${business.name} — Locale QR Afişi',
            text:
                '${business.name} için yazdırmaya hazır Locale QR puanlama afişi.',
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Afiş paylaşılamadı: $e')),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _copyLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('QR bağlantısı panoya kopyalandı.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final businessAsync = ref.watch(myBusinessProvider);
    final qrTokenAsync = ref.watch(myBusinessQrTokenProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('QR Puanlama Afişim')),
      body: businessAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorStateView(
          onRetry: () {
            ref.invalidate(myBusinessProvider);
            ref.invalidate(myBusinessQrTokenProvider);
          },
        ),
        data: (business) {
          if (business == null || !business.isApproved) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'QR afişi yalnızca onaylı kurumsal hesaplar için oluşturulur.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return qrTokenAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => ErrorStateView(
              message:
                  'QR anahtarı alınamadı. Veritabanında 004_verified_reviews.sql migration\'ının uygulandığından emin ol.\n($err)',
              onRetry: () => ref.invalidate(myBusinessQrTokenProvider),
            ),
            data: (qrToken) {
              if (qrToken == null || qrToken.isEmpty) {
                return const SizedBox.shrink();
              }

              final qrUrl = BusinessReviewRepository.buildQrCheckinUrl(
                businessId: business.id,
                qrToken: qrToken,
              );

              return ResponsiveCenter(
                maxWidth: 520,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
                  children: [
                    // Çıktı alınabilir yüksek kaliteli bordo Locale QR afişi
                    RepaintBoundary(
                      key: _posterKey,
                      child: _PrintableLocaleQrPoster(
                        business: business,
                        qrUrl: qrUrl,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Aksiyon butonları
                    FilledButton.icon(
                      onPressed: _exporting
                          ? null
                          : () => _sharePosterPng(business),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.brandCrimson,
                        foregroundColor: Colors.white,
                      ),
                      icon: _exporting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.print_outlined),
                      label: const Text('Afişi PNG Paylaş / Yazdır'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _copyLink(qrUrl),
                      icon: const Icon(Icons.link_rounded),
                      label: const Text('QR Bağlantısını Kopyala'),
                    ),
                    const SizedBox(height: 18),

                    // İşletme sahibine pratik bilgilendirme kutusu
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.verified_user_outlined,
                                  size: 18,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Nasıl Çalışır?',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              '• Bu QR kodu işletmene özel ve sabittir; bir kez çıktı alıp kasaya veya masalara koyman yeterlidir.\n'
                              '• Müşterilerin kodu okuttuğunda hem güncel kampanyalarını görür hem de mekânda oldukları GPS ile doğrulanarak (≤ 200 m) 5 saniyede puan verir.\n'
                              '• Sahte/uzaktan puanlama engellenir; puan ortalaman en az 3 farklı doğrulanmış ziyaretçi oyladığında herkese görünür olur.',
                              style: TextStyle(fontSize: 13, height: 1.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Çıktı alınmak üzere tasarlanmış bordo çerçeveli Locale QR Afişi.
class _PrintableLocaleQrPoster extends StatelessWidget {
  const _PrintableLocaleQrPoster({
    required this.business,
    required this.qrUrl,
  });

  final Business business;
  final String qrUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.brandCream,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.brandCrimson, width: 3.5),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandCrimson.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Üst Bordo Marka Şeridi
          Container(
            width: double.infinity,
            color: AppTheme.brandCrimson,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/icon/locale_logo.png',
                          width: 34,
                          height: 34,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'locale',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'DOĞRULANMIŞ ZİYARETÇİ PUANI',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Orta QR Çerçevesi
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 14),
            child: Column(
              children: [
                Text(
                  business.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF1B212C),
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${business.categoryEnum.label} • ${business.district}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF667085),
                  ),
                ),
                const SizedBox(height: 18),

                // Bordo çerçeveli QR kutusu + ortada minik Locale amblemi
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.brandCrimson.withValues(alpha: 0.85),
                      width: 2.5,
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      QrImageView(
                        data: qrUrl,
                        version: QrVersions.auto,
                        size: 210,
                        errorCorrectionLevel: QrErrorCorrectLevel.H,
                        eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: AppTheme.brandCrimson,
                        ),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: Color(0xFF1B212C),
                        ),
                      ),
                      Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.brandCrimson,
                            width: 1.8,
                          ),
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/icon/locale_logo.png',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                const Text(
                  'QR kodu okut, güncel kampanyalarımızı gör & mekânımızı puanla!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1B212C),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.star_rounded, size: 18, color: Color(0xFFE09F1F)),
                    Icon(Icons.star_rounded, size: 18, color: Color(0xFFE09F1F)),
                    Icon(Icons.star_rounded, size: 18, color: Color(0xFFE09F1F)),
                    Icon(Icons.star_rounded, size: 18, color: Color(0xFFE09F1F)),
                    Icon(Icons.star_rounded, size: 18, color: Color(0xFFE09F1F)),
                  ],
                ),
              ],
            ),
          ),

          // Alt Bilgi Şeridi
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            color: const Color(0xFFF3ECE4),
            child: const Text(
              'Yalnızca mekândaki gerçek ziyaretçiler puanlayabilir • locale',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5E0F14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
