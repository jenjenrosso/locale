import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../app/theme.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/constants/business_categories.dart';
import '../../../../core/utils/date_formatters.dart';
import '../../../../core/utils/external_launcher.dart';
import '../../domain/feed_post.dart';

/// Instagram Hikayeler / WhatsApp Durum için 9:16 paylaşım kartı stilleri.
enum StoryCardStyle {
  classic(label: 'Klasik', icon: Icons.dashboard_outlined),
  editorial(label: 'Editorial', icon: Icons.auto_stories_outlined),
  darkGlass(label: 'Gece Camı', icon: Icons.nights_stay_outlined);

  const StoryCardStyle({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

/// Etkinlik/ilan detayından 9:16 Hikaye görseli oluşturup paylaşma ve
/// metin/link paylaşma seçeneklerini sunan alt pencereyi açar.
Future<void> showStoryShareSheet({
  required BuildContext context,
  required FeedPost post,
  required Future<void> Function() onShareText,
  VoidCallback? onStoryShared,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _StoryShareSheet(
      post: post,
      onShareText: onShareText,
      onStoryShared: onStoryShared,
    ),
  );
}

class _StoryShareSheet extends StatefulWidget {
  const _StoryShareSheet({
    required this.post,
    required this.onShareText,
    this.onStoryShared,
  });

  final FeedPost post;
  final Future<void> Function() onShareText;
  final VoidCallback? onStoryShared;

  @override
  State<_StoryShareSheet> createState() => _StoryShareSheetState();
}

class _StoryShareSheetState extends State<_StoryShareSheet> {
  final _cardKey = GlobalKey();
  StoryCardStyle _selectedStyle = StoryCardStyle.classic;
  bool _exporting = false;

  void _cycleStyle(int delta) {
    final values = StoryCardStyle.values;
    final nextIdx =
        (values.indexOf(_selectedStyle) + delta + values.length) %
        values.length;
    setState(() => _selectedStyle = values[nextIdx]);
  }

  Future<void> _exportAndShareStory() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      // Çerçevenin son halinin tam rasterize olmasını bekle.
      await WidgetsBinding.instance.endOfFrame;

      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Hikaye görseli hazırlanamadı.');
      }

      // 360x640 mantıksal tuval x 3.0 = tam 1080x1920 (9:16 HD Story).
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) {
        throw Exception('PNG verisi oluşturulamadı.');
      }

      final bytes = byteData.buffer.asUint8List();
      final shortId = widget.post.id.length >= 8
          ? widget.post.id.substring(0, 8)
          : widget.post.id;
      final fileName = 'locale_story_${_selectedStyle.name}_$shortId.png';

      widget.onStoryShared?.call();
      await ExternalLauncher.shareImageBytes(
        bytes: bytes,
        fileName: fileName,
        subject: '${widget.post.title} — ${AppConfig.appName}',
        text: '${widget.post.title} • ${AppConfig.appName} uygulamasında keşfet',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hikaye görseli paylaşılamadı: $e')),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _handleTextShare() async {
    Navigator.of(context).pop();
    await widget.onShareText();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final previewMaxHeight = (screenHeight * 0.56).clamp(300.0, 520.0);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Tutamaç
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),

          // Üst başlık
          Row(
            children: [
              Icon(
                Icons.auto_awesome_outlined,
                color: AppTheme.brandCrimson,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Hikaye Kartı Paylaş',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Kapat',
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 3 stil seçici (Klasik / Editorial / Gece Camı)
          Row(
            children: [
              for (int i = 0; i < StoryCardStyle.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _StyleChipButton(
                    style: StoryCardStyle.values[i],
                    selected: _selectedStyle == StoryCardStyle.values[i],
                    onTap: () =>
                        setState(() => _selectedStyle = StoryCardStyle.values[i]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),

          // Canlı 9:16 önizleme (yatay kaydırmayla da stil değiştirilebilir)
          GestureDetector(
            onHorizontalDragEnd: (details) {
              final vx = details.primaryVelocity ?? 0;
              if (vx < -250) {
                _cycleStyle(1);
              } else if (vx > 250) {
                _cycleStyle(-1);
              }
            },
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: previewMaxHeight),
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.16),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: RepaintBoundary(
                      key: _cardKey,
                      child: StoryCardCanvas(
                        post: widget.post,
                        style: _selectedStyle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Ana aksiyon: PNG Hikaye Paylaş
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _exporting ? null : _exportAndShareStory,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.brandCrimson,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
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
                  : const Icon(Icons.ios_share_rounded, size: 20),
              label: Text(
                _exporting
                    ? 'Görsel hazırlanıyor...'
                    : 'Hikaye Görselini Paylaş (9:16)',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // İkincil aksiyon: Metin & Link Paylaş
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _exporting ? null : _handleTextShare,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.link_rounded, size: 19),
              label: const Text(
                'Metin & Link Olarak Paylaş',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StyleChipButton extends StatelessWidget {
  const _StyleChipButton({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final StoryCardStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? AppTheme.brandCrimson
          : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                style.icon,
                size: 16,
                color: selected
                    ? Colors.white
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  style.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? Colors.white
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sabit `360 x 640` (9:16) mantıksal tuval üzerinde seçilen şablonu çizen widget.
/// `pixelRatio: 3.0` ile yakalandığında tam `1080 x 1920` HD Hikaye PNG üretir.
class StoryCardCanvas extends StatelessWidget {
  const StoryCardCanvas({
    super.key,
    required this.post,
    required this.style,
  });

  static const double canvasWidth = 360;
  static const double canvasHeight = 640;

  final FeedPost post;
  final StoryCardStyle style;

  @override
  Widget build(BuildContext context) {
    final data = _StoryCardData.fromPost(post);
    return SizedBox(
      width: canvasWidth,
      height: canvasHeight,
      child: switch (style) {
        StoryCardStyle.classic => _ClassicStoryCard(data: data),
        StoryCardStyle.editorial => _EditorialStoryCard(data: data),
        StoryCardStyle.darkGlass => _DarkGlassStoryCard(data: data),
      },
    );
  }
}

class _StoryCardData {
  const _StoryCardData({
    required this.title,
    required this.cityUpper,
    required this.typeUpper,
    required this.dateTimeLabel,
    required this.locationLabel,
    required this.priceLabel,
    required this.isFree,
    required this.imageUrl,
    required this.qrUrl,
    required this.postType,
  });

  final String title;
  final String cityUpper;
  final String typeUpper;
  final String dateTimeLabel;
  final String locationLabel;
  final String? priceLabel;
  final bool isFree;
  final String? imageUrl;
  final String qrUrl;
  final PostType postType;

  bool get hasImage => imageUrl != null && imageUrl!.trim().isNotEmpty;

  factory _StoryCardData.fromPost(FeedPost post) {
    final dateTimeLabel = _formatStoryDate(post);
    final locationLabel = _formatStoryLocation(post);
    return _StoryCardData(
      title: post.title.trim(),
      cityUpper: _toTurkishUpper(post.cityName.trim()),
      typeUpper: _toTurkishUpper(post.postType.singularLabel),
      dateTimeLabel: dateTimeLabel,
      locationLabel: locationLabel,
      priceLabel: post.priceText,
      isFree: post.isFreeEvent,
      imageUrl: post.imageUrl,
      qrUrl: post.effectiveTicketUrl ?? AppConfig.appStoreUrl,
      postType: post.postType,
    );
  }

  static String _formatStoryDate(FeedPost post) {
    if (post.eventStartAt != null) {
      final tr = DateFormatters.toIstanbul(post.eventStartAt!);
      try {
        return DateFormat('d MMMM EEEE • HH:mm', 'tr_TR').format(tr);
      } catch (_) {
        // Test ortamında locale başlatılmadıysa güvenli yedek.
        final d = tr.day.toString().padLeft(2, '0');
        final m = tr.month.toString().padLeft(2, '0');
        final hh = tr.hour.toString().padLeft(2, '0');
        final mm = tr.minute.toString().padLeft(2, '0');
        return '$d.$m.${tr.year} • $hh:$mm';
      }
    }
    if (post.postType == PostType.job && post.workType != null) {
      return post.workType!.label;
    }
    if (post.discountBadge != null) {
      return post.discountBadge!;
    }
    try {
      return DateFormatters.formatDate(post.expiresAt);
    } catch (_) {
      final tr = DateFormatters.toIstanbul(post.expiresAt);
      return '${tr.day}.${tr.month}.${tr.year}';
    }
  }

  static String _formatStoryLocation(FeedPost post) {
    final district = post.district.trim();
    final city = post.cityName.trim();
    final districtCity = (district.isNotEmpty &&
            district.toLowerCase() != city.toLowerCase())
        ? '$district, $city'
        : city;

    final venue = post.eventLocationName?.trim();
    if (venue != null && venue.isNotEmpty) {
      final lowerVenue = venue.toLowerCase();
      final hasCity = city.isNotEmpty && lowerVenue.contains(city.toLowerCase());
      final hasDistrict =
          district.isNotEmpty && lowerVenue.contains(district.toLowerCase());
      if (hasCity) return venue;
      if (hasDistrict) return '$venue, $city';
      return '$venue • $districtCity';
    }

    final address = post.businessAddress?.trim();
    if (address != null && address.isNotEmpty) {
      return address;
    }
    return districtCity;
  }

  static String _toTurkishUpper(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      if (ch == 'i') {
        buffer.write('İ');
      } else if (ch == 'ı') {
        buffer.write('I');
      } else {
        buffer.write(ch.toUpperCase());
      }
    }
    return buffer.toString();
  }
}

/// 1. ŞABLON — KLASİK LOCALE (Bordo–krem marka çerçevesi + bilgi kartı + QR)
class _ClassicStoryCard extends StatelessWidget {
  const _ClassicStoryCard({required this.data});

  final _StoryCardData data;

  static const Color _deepCrimson = Color(0xFF7A1525);
  static const Color _crimsonTop = Color(0xFF8C1928);
  static const Color _warmCream = Color(0xFFFAF5F0);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _warmCream,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Üst derin bordo alan
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 286,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [_crimsonTop, _deepCrimson],
                ),
              ),
            ),
          ),

          // Üst Logo + Şehir Etiketi
          Positioned(
            top: 26,
            left: 24,
            right: 24,
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.22),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/icon/locale_logo.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 11),
                Text(
                  '${data.cityUpper} • ${data.typeUpper}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 2.1,
                  ),
                ),
              ],
            ),
          ),

          // Orta Etkinlik Afişi (bordo–krem birleşim çizgisine taşan kart)
          Positioned(
            top: 124,
            left: 26,
            right: 26,
            height: 214,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.9),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.20),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: _StoryPosterImage(data: data),
            ),
          ),

          // Yüzen Krem Bilgi Kartı
          Positioned(
            top: 358,
            left: 26,
            right: 26,
            bottom: 92,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFFDFBF8),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEAE1D8)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (data.priceLabel != null) ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: data.isFree
                              ? const Color(0xFFE3F5EC)
                              : const Color(0xFFECE6F9),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          data.priceLabel!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: data.isFree
                                ? const Color(0xFF146C43)
                                : const Color(0xFF452C8E),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    data.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF1A1617),
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      height: 1.18,
                      letterSpacing: -0.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _InfoRow(
                    icon: Icons.calendar_today_outlined,
                    text: data.dateTimeLabel,
                    iconColor: const Color(0xFF4A4142),
                    textColor: const Color(0xFF2F292A),
                    fontWeight: FontWeight.w600,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 6),
                  _InfoRow(
                    icon: Icons.location_on_outlined,
                    text: data.locationLabel,
                    iconColor: const Color(0xFF4A4142),
                    textColor: const Color(0xFF3E3738),
                    fontWeight: FontWeight.w500,
                    maxLines: 2,
                  ),
                ],
              ),
            ),
          ),

          // Alt Bordo Şerit + Gerçek QR Kod
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 74,
            child: Container(
              color: _deepCrimson,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Şehrin ritmini keşfet • locale uygulamasında',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.94),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 48,
                    height: 48,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: QrImageView(
                      data: data.qrUrl,
                      version: QrVersions.auto,
                      padding: EdgeInsets.zero,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: _deepCrimson,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: _deepCrimson,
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

/// 2. ŞABLON — EDITORIAL (Tam ekran afiş + koyu bordo alt geçiş + dergi tipografisi)
class _EditorialStoryCard extends StatelessWidget {
  const _EditorialStoryCard({required this.data});

  final _StoryCardData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF14070A),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Tam ekran arka plan görseli
          _StoryPosterImage(data: data, editorialFallback: true),

          // Üst okunabilirlik gölgesi
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 170,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xC81C060B),
                    const Color(0x55120508),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // Alt dramatik bordo-siyah geçiş
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 390,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.36, 0.68, 1.0],
                  colors: [
                    Colors.transparent,
                    const Color(0xB817060A),
                    const Color(0xEB1A060B),
                    const Color(0xFF260810),
                  ],
                ),
              ),
            ),
          ),

          // Üst Başlık: Sol 'locale' · Sağ Şehir Rozeti
          Positioned(
            top: 38,
            left: 26,
            right: 26,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'locale',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.9,
                    shadows: [
                      Shadow(
                        color: Color(0x70000000),
                        blurRadius: 10,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                      width: 1.1,
                    ),
                  ),
                  child: Text(
                    data.cityUpper,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Alt Editorial Bilgi Bloğu
          Positioned(
            left: 26,
            right: 26,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (data.priceLabel != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: data.isFree
                          ? const Color(0xFF1F9D63)
                          : const Color(0xFFE03A52),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      data.priceLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  data.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    height: 1.12,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.28),
                ),
                const SizedBox(height: 13),
                _InfoRow(
                  icon: Icons.calendar_today_outlined,
                  text: data.dateTimeLabel,
                  iconColor: Colors.white.withValues(alpha: 0.88),
                  textColor: Colors.white.withValues(alpha: 0.95),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  maxLines: 1,
                ),
                const SizedBox(height: 7),
                _InfoRow(
                  icon: Icons.location_on_outlined,
                  text: data.locationLabel,
                  iconColor: Colors.white.withValues(alpha: 0.85),
                  textColor: Colors.white.withValues(alpha: 0.88),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  maxLines: 2,
                ),
                const SizedBox(height: 22),
                Center(
                  child: Text(
                    'locale uygulamasında keşfet',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.60),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.3,
                    ),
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

/// 3. ŞABLON — GECE CAMI (Dark Glass: bulanık afiş arka plan + buzlu cam bilgi kartı)
class _DarkGlassStoryCard extends StatelessWidget {
  const _DarkGlassStoryCard({required this.data});

  final _StoryCardData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF280B12),
            Color(0xFF150A0E),
            Color(0xFF0D0A0C),
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Bulanıklaştırılmış tam ekran ambiyans arka planı
          if (data.hasImage)
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 26, sigmaY: 26),
                child: Transform.scale(
                  scale: 1.15,
                  child: CachedNetworkImage(
                    imageUrl: data.imageUrl!,
                    fit: BoxFit.cover,
                    fadeInDuration: Duration.zero,
                    fadeOutDuration: Duration.zero,
                    errorWidget: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),

          // Koyu bordo-antrasit ambiyans katmanı
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xAA16060A),
                    const Color(0x96140A0D),
                    const Color(0xD80D080A),
                  ],
                ),
              ),
            ),
          ),

          // Üst Logo + Şehir Hapı
          Positioned(
            top: 38,
            left: 24,
            right: 24,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/icon/locale_logo.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Text(
                      '${data.cityUpper} • ${data.typeUpper}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Orta Vurgulu Afiş Kartı
          Positioned(
            top: 94,
            left: 44,
            right: 44,
            height: 274,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.22),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.50),
                    blurRadius: 26,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: _StoryPosterImage(data: data),
            ),
          ),

          // Alt Yarı Saydam Buzlu Cam Bilgi Kartı
          Positioned(
            top: 392,
            left: 28,
            right: 28,
            bottom: 66,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: 0.14),
                    Colors.white.withValues(alpha: 0.06),
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.22),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(18, 15, 18, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    data.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      height: 1.18,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (data.priceLabel != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: data.isFree
                            ? const Color(0xFF1F9D63)
                            : const Color(0xFFD92E4B),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        data.priceLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 11),
                  _InfoRow(
                    icon: Icons.calendar_today_outlined,
                    text: data.dateTimeLabel,
                    iconColor: Colors.white.withValues(alpha: 0.84),
                    textColor: Colors.white.withValues(alpha: 0.94),
                    fontWeight: FontWeight.w600,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 6),
                  _InfoRow(
                    icon: Icons.location_on_outlined,
                    text: data.locationLabel,
                    iconColor: Colors.white.withValues(alpha: 0.82),
                    textColor: Colors.white.withValues(alpha: 0.86),
                    fontWeight: FontWeight.w500,
                    maxLines: 2,
                  ),
                ],
              ),
            ),
          ),

          // Alt Marka İmzası
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            child: Center(
              child: Text(
                'locale uygulamasında keşfet',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.62),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.text,
    required this.iconColor,
    required this.textColor,
    this.fontSize = 12,
    this.fontWeight = FontWeight.w500,
    this.maxLines = 1,
  });

  final IconData icon;
  final String text;
  final Color iconColor;
  final Color textColor;
  final double fontSize;
  final FontWeight fontWeight;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1.5),
          child: Icon(icon, size: 14.5, color: iconColor),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: textColor,
              fontSize: fontSize,
              fontWeight: fontWeight,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

/// Etkinlik afişini (varsa) veya fotoğrafı olmayan resmi/ücretsiz etkinlikler
/// için şık markalı yedek görseli çizer.
class _StoryPosterImage extends StatelessWidget {
  const _StoryPosterImage({
    required this.data,
    this.editorialFallback = false,
  });

  final _StoryCardData data;
  final bool editorialFallback;

  @override
  Widget build(BuildContext context) {
    if (!data.hasImage) {
      return _buildFallback();
    }
    return CachedNetworkImage(
      imageUrl: data.imageUrl!,
      fit: BoxFit.cover,
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholder: (_, _) => _buildFallback(),
      errorWidget: (_, _, _) => _buildFallback(),
    );
  }

  Widget _buildFallback() {
    final accent = AppTheme.accentForPostType(data.postType);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: editorialFallback
              ? [
                  const Color(0xFF6B1322),
                  Color.lerp(accent, const Color(0xFF1F0914), 0.55)!,
                  const Color(0xFF14070B),
                ]
              : [
                  Color.lerp(AppTheme.brandCrimson, accent, 0.35)!,
                  Color.lerp(accent, const Color(0xFF211329), 0.45)!,
                ],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28,
            bottom: -24,
            child: Icon(
              data.postType.icon,
              size: 160,
              color: Colors.white.withValues(alpha: 0.10),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Icon(
                      data.postType.icon,
                      size: 30,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    data.cityUpper,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2.2,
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
