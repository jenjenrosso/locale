import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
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

  /// Etkinliği tek dokunuşla Google Takvim'e (veya tarayıcı takvimine) ekler.
  /// Ek yerel izin gerektirmez; Android ve iOS'ta doğrudan çalışır.
  static Future<bool> addToGoogleCalendar({
    required String title,
    required DateTime startAt,
    DateTime? endAt,
    String? location,
    String? details,
  }) async {
    final startUtc = startAt.toUtc();
    final endUtc = (endAt != null && endAt.isAfter(startAt))
        ? endAt.toUtc()
        : startUtc.add(const Duration(hours: 2));

    String fmt(DateTime d) {
      String two(int v) => v.toString().padLeft(2, '0');
      return '${d.year}${two(d.month)}${two(d.day)}T'
          '${two(d.hour)}${two(d.minute)}${two(d.second)}Z';
    }

    final params = <String, String>{
      'action': 'TEMPLATE',
      'text': title.trim(),
      'dates': '${fmt(startUtc)}/${fmt(endUtc)}',
    };
    if (location != null && location.trim().isNotEmpty) {
      params['location'] = location.trim();
    }
    if (details != null && details.trim().isNotEmpty) {
      params['details'] = details.trim();
    }

    final uri = Uri.https('calendar.google.com', '/calendar/render', params);
    return _launchExternal(uri);
  }

  static Future<ShareResult> sharePost({
    required String title,
    required String businessName,
    required String cityName,
    required String district,
    String? highlightLine,
    String? venue,
    String? priceText,
    String? sourceUrl,
  }) async {
    final buffer = StringBuffer()..writeln(title);
    if (highlightLine != null && highlightLine.isNotEmpty) {
      buffer.writeln('📅 $highlightLine');
    }
    final locLabel = (venue != null && venue.trim().isNotEmpty)
        ? '${venue.trim()} ($district, $cityName)'
        : '$district, $cityName';
    buffer.writeln('📍 $locLabel');
    if (priceText != null && priceText.trim().isNotEmpty) {
      buffer.writeln('🎟️ ${priceText.trim()}');
    } else if (businessName.trim().isNotEmpty) {
      buffer.writeln('🏛️ ${businessName.trim()}');
    }
    if (sourceUrl != null && sourceUrl.trim().isNotEmpty) {
      buffer.writeln('🔗 ${sourceUrl.trim()}');
    }
    buffer
      ..writeln()
      ..write(
        '${AppConfig.appName} ile şehrindeki etkinlikleri kaçırma: ${AppConfig.appStoreUrl}',
      );

    return SharePlus.instance.share(
      ShareParams(
        text: buffer.toString(),
        subject: title,
      ),
    );
  }

  /// Üretilen PNG görselini (ör. 9:16 Hikaye kartı) sistem paylaşım menüsüyle
  /// (Instagram Hikayeler, WhatsApp Durum vb.) paylaşır.
  static Future<ShareResult> shareImageBytes({
    required Uint8List bytes,
    required String fileName,
    String? subject,
    String? text,
  }) async {
    if (kIsWeb) {
      return SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: fileName,
              mimeType: 'image/png',
            ),
          ],
          subject: subject,
          text: text,
        ),
      );
    }
    final dir = await getTemporaryDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File('${dir.path}/$safeName');
    await file.writeAsBytes(bytes, flush: true);
    return SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        subject: subject,
        text: text,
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
