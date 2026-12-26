import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';

/// Harici uygulama yönlendirmeleri (WhatsApp, Telefon, Google Haritalar,
/// Instagram, web URL'leri ve paylaşım).
abstract final class ExternalLauncher {
  /// Türkiye telefon numarasını `wa.me` için yalnızca rakam formatına getirir.
  /// Örn. `0555 123 45 67` -> `905551234567`, `+90 555...` -> `90555...`.
  static String normalizeTurkishWhatsAppNumber(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('90') && digits.length >= 12) {
      return digits;
    }
    if (digits.startsWith('0') && digits.length == 11) {
      return '9$digits';
    }
    if (digits.length == 10 && digits.startsWith('5')) {
      return '90$digits';
    }
    return digits;
  }

  static Future<bool> openWhatsApp({
    required String phone,
    String? prefilledMessage,
  }) async {
    final normalized = normalizeTurkishWhatsAppNumber(phone);
    if (normalized.isEmpty) return false;

    final uri = Uri.https(
      'wa.me',
      '/$normalized',
      prefilledMessage != null && prefilledMessage.isNotEmpty
          ? {'text': prefilledMessage}
          : null,
    );
    return _launchExternal(uri);
  }

  static Future<bool> openPhoneDialer(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return false;
    final uri = Uri(scheme: 'tel', path: cleaned);
    return _launchExternal(uri);
  }

  static Future<bool> openMapsUrl(String mapsUrl) async {
    final uri = Uri.tryParse(mapsUrl.trim());
    if (uri == null || !uri.hasScheme) return false;
    return _launchExternal(uri);
  }

  static Future<bool> openInstagram(String handle) async {
    final cleanHandle = handle.trim().replaceFirst(RegExp(r'^@+'), '');
    if (cleanHandle.isEmpty) return false;
    final uri = Uri.https('instagram.com', '/$cleanHandle');
    return _launchExternal(uri);
  }

  static Future<bool> openWebUrl(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme) return false;
    return _launchExternal(uri);
  }

  /// Bilet ve etkinlik sayfalarını Chrome Custom Tabs (inAppBrowserView) ile
  /// uygulama içinden kopmadan açar; cihazın mevcut Chrome/Google oturumunu ve
  /// otomatik doldurma bilgilerini paylaşır. Desteklenmezse harici tarayıcıya düşer.
  static Future<bool> openInAppBrowser(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      return false;
    }
    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.inAppBrowserView,
        browserConfiguration: const BrowserConfiguration(showTitle: true),
      );
      if (opened) return true;
    } catch (_) {
      // Custom Tabs desteklenmiyorsa harici tarayıcı ile devam edilir.
    }
    return _launchExternal(uri);
  }

  static Future<ShareResult> sharePost({
    required String title,
    required String businessName,
    required String cityName,
    required String district,
    String? highlightLine,
  }) async {
    final buffer = StringBuffer()
      ..writeln('$title — $businessName')
      ..writeln('$district, $cityName');
    if (highlightLine != null && highlightLine.isNotEmpty) {
      buffer.writeln(highlightLine);
    }
    buffer
      ..writeln()
      ..write(
        '${AppConfig.appName} uygulamasında gör: ${AppConfig.appStoreUrl}',
      );

    return SharePlus.instance.share(
      ShareParams(
        text: buffer.toString(),
        subject: title,
      ),
    );
  }

  static Future<bool> _launchExternal(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
