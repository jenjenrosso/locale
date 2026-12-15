import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../app/theme.dart';
import '../data/business_review_repository.dart';
import 'business_providers.dart';
import 'widgets/verified_rating_sheet.dart';

/// Bireysel kullanıcıların işletmedeki Locale QR afişini okutup
/// mekânı doğrulayarak puanlamasını sağlayan kamera ekranı.
class QrCheckinScannerScreen extends ConsumerStatefulWidget {
  const QrCheckinScannerScreen({super.key});

  @override
  ConsumerState<QrCheckinScannerScreen> createState() =>
      _QrCheckinScannerScreenState();
}

class _QrCheckinScannerScreenState
    extends ConsumerState<QrCheckinScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _handling = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handling) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty) continue;
      final payload = BusinessReviewRepository.parseQrPayload(raw);
      if (payload == null) continue;

      setState(() => _handling = true);
      await _controller.stop();

      try {
        final business = await ref
            .read(businessRepositoryProvider)
            .fetchBusinessById(payload.businessId);
        if (!mounted) return;

        if (business == null || !business.isApproved) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bu QR koda ait onaylı bir işletme bulunamadı.'),
            ),
          );
          setState(() => _handling = false);
          await _controller.start();
          return;
        }

        final ok = await runVerifiedQrCheckin(
          context: context,
          ref: ref,
          business: business,
          qrToken: payload.qrToken,
        );
        if (!mounted) return;

        if (ok) {
          context.go('/business/${business.id}');
        } else {
          setState(() => _handling = false);
          await _controller.start();
        }
        return;
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('QR okuma sırasında hata oluştu: $e')),
        );
        setState(() => _handling = false);
        await _controller.start();
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return Scaffold(
        appBar: AppBar(title: const Text('QR Okut & Puanla')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'QR kod tarama özelliği Android uygulamasında kamera üzerinden çalışır. '
              'Telefon kamerasıyla bir Locale QR afişi okuttuğunda doğrudan ilgili işletme sayfasına yönlendirilirsin.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('QR Okut & Puanla'),
        actions: [
          IconButton(
            tooltip: _torchOn ? 'Flaş Kapat' : 'Flaş Aç',
            onPressed: () async {
              await _controller.toggleTorch();
              if (mounted) setState(() => _torchOn = !_torchOn);
            },
            icon: Icon(
              _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
            ),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
          ),
          // Ortada bordo odak çerçevesi
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppTheme.brandCrimson,
                  width: 3.5,
                ),
              ),
            ),
          ),
          // Alt bilgilendirme kutusu
          Positioned(
            left: 20,
            right: 20,
            bottom: 36,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.qr_code_scanner_rounded,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _handling
                          ? 'İşletme ve konum doğrulanıyor...'
                          : 'İşletmedeki Locale QR afişini kare çerçeveye hizala.',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
