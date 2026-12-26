import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/constants/business_categories.dart';
import '../../../core/utils/geo_utils.dart';

part 'feed_post.freezed.dart';
part 'feed_post.g.dart';

/// `public.feed_posts` view'ından dönen, işletme bilgisiyle zenginleştirilmiş aktif ilan.
@freezed
abstract class FeedPost with _$FeedPost {
  const FeedPost._();

  const factory FeedPost({
    required String id,
    required String businessId,
    required String cityId,
    required String cityName,
    required String district,
    required String type,
    required String title,
    required String description,
    String? imageUrl,
    required String status,
    required DateTime startsAt,
    required DateTime expiresAt,
    DateTime? eventStartAt,
    @Default(<String, dynamic>{}) Map<String, dynamic> meta,
    @Default(0) int viewCount,
    @Default(0) int whatsappClickCount,
    @Default(0) int callClickCount,
    @Default(0) int directionsClickCount,
    @Default(0) int shareCount,
    required DateTime createdAt,
    required String businessName,
    String? businessLogoUrl,
    required String businessCategory,
    required String businessDistrict,
    required String businessPhone,
    String? businessWhatsappPhone,
    String? businessMapsUrl,
    String? businessInstagramHandle,
    String? businessAddress,
    @Default('public') String audience,
  }) = _FeedPost;

  factory FeedPost.fromJson(Map<String, dynamic> json) =>
      _$FeedPostFromJson(json);

  PostType get postType => PostType.fromValue(type);

  PostAudience get audienceEnum => PostAudience.fromValue(audience);

  bool get isMembersOnly => audienceEnum == PostAudience.members;

  BusinessCategory get categoryEnum =>
      BusinessCategory.fromValue(businessCategory);

  WorkType? get workType => WorkType.fromValue(meta['work_type'] as String?);

  String? get salaryText => _nonEmpty(meta['salary_text'] as String?);

  String? get discountBadge => _nonEmpty(meta['discount_badge'] as String?);

  bool get isFreeEvent => (meta['price_type'] as String?) == 'free';

  String? get priceText {
    if (isFreeEvent) return 'Ücretsiz';
    return _nonEmpty(meta['price_text'] as String?);
  }

  String? get eventLocationName => _nonEmpty(meta['location_name'] as String?);

  /// Etkinlik için özel harita linki varsa onu, yoksa işletme harita linkini döndürür.
  String? get effectiveMapsUrl =>
      _nonEmpty(meta['location_maps_url'] as String?) ??
      _nonEmpty(businessMapsUrl);

  static final RegExp _urlInTextRe = RegExp(r'https?://[^\s\)\]>"]+');
  static final RegExp _trailingAttributionRe = RegExp(
    r'\s*(?:Kaynak\s*:\s*[^\n]*?https?://\S+[^\n]*)\s*$',
    caseSensitive: false,
  );
  static final RegExp _attributionNameRe = RegExp(
    r'Kaynak\s*:\s*([^—\-\n]+?)\s*[—\-]\s*https?://',
    caseSensitive: false,
  );

  /// İlanın harici kaynak/bilet web adresi (varsa sentetik `#...` dedupe parçasını temizler).
  String? get sourceUrl {
    final fromMeta = _nonEmpty(meta['source_url'] as String?);
    if (fromMeta != null) {
      final cleaned = _normalizeHttpUrl(fromMeta, stripFragment: true);
      if (cleaned != null) return cleaned;
    }

    final match = _urlInTextRe.firstMatch(description);
    if (match != null) {
      final raw = match.group(0)!.replaceAll(RegExp(r'[.,;!?]+$'), '');
      return _normalizeHttpUrl(raw, stripFragment: true);
    }
    return null;
  }

  /// Doğrudan bilet satış linki (`meta.ticket_url`).
  String? get ticketUrl {
    final raw = _nonEmpty(meta['ticket_url'] as String?);
    if (raw == null) return null;
    return _normalizeHttpUrl(raw, stripFragment: false);
  }

  /// Bilet satın alma için kullanılacak etkin URL (`ticket_url` -> `source_url`).
  String? get effectiveTicketUrl => ticketUrl ?? sourceUrl;

  /// Bilet sitesinin sade alan adı (örn. `enjoyvent.com`, `biletinial.com`).
  String? get ticketHost {
    final url = effectiveTicketUrl;
    if (url == null) return null;
    final host = Uri.tryParse(url)?.host.trim();
    if (host == null || host.isEmpty) return null;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  /// Ücretli veya doğrudan bilet bağlantılı etkinlik olup olmadığını döndürür.
  bool get isTicketedEvent =>
      postType == PostType.event &&
      (!isFreeEvent || ticketUrl != null) &&
      effectiveTicketUrl != null;

  /// Kaynak sitenin kullanıcıya gösterilecek kısa adı (örn. "Enjoyvent", "Çanakkale Belediyesi").
  String? get sourceName {
    final fromMeta = _nonEmpty(meta['source_name'] as String?);
    if (fromMeta != null) return fromMeta;

    final match = _attributionNameRe.firstMatch(description);
    if (match != null) {
      final parsed = _nonEmpty(match.group(1));
      if (parsed != null) return parsed;
    }

    return sourceHost;
  }

  /// Kaynak URL'nin sade alan adı (örn. `enjoyvent.com`, `canakkale.bel.tr`).
  String? get sourceHost {
    final url = sourceUrl;
    if (url == null) return null;
    final host = Uri.tryParse(url)?.host.trim();
    if (host == null || host.isEmpty) return null;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  /// Kaynak site butonu ayrıca gösterildiğinde açıklama sonundaki ham URL satırını gizler.
  String get displayDescription {
    final trimmed = description.trim();
    if (sourceUrl == null) return trimmed;
    final stripped = trimmed.replaceFirst(_trailingAttributionRe, '').trim();
    return stripped.isEmpty ? trimmed : stripped;
  }

  String? _normalizeHttpUrl(String raw, {required bool stripFragment}) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      return null;
    }
    return stripFragment ? uri.removeFragment().toString() : uri.toString();
  }

  /// İlanın haritada gösterilecek koordinatı (`meta.lat/lng` -> harita URL'si -> bilinen mekan/ilçe).
  GeoPoint? get coordinates {
    final lat = (meta['lat'] as num?)?.toDouble();
    final lng = (meta['lng'] as num?)?.toDouble();
    if (lat != null && lng != null) {
      return GeoPoint(lat, lng);
    }

    final fromUrl = GeoUtils.parseCoordinatesFromUrl(effectiveMapsUrl);
    if (fromUrl != null) return fromUrl;

    if (cityId == 'canakkale') {
      return GeoUtils.resolveKnownCanakkaleLocation(
        venueName: eventLocationName,
        businessName: businessName,
        address: businessAddress,
        district: district,
      )?.point;
    }
    return null;
  }

  /// Koordinatın kesin mekan/GPS verisinden gelip gelmediğini belirtir (ilçe merkezi tahmini değil).
  bool get hasExactCoordinates {
    if (meta['lat'] is num && meta['lng'] is num) return true;
    if (GeoUtils.parseCoordinatesFromUrl(effectiveMapsUrl) != null) return true;
    if (cityId == 'canakkale') {
      final resolved = GeoUtils.resolveKnownCanakkaleLocation(
        venueName: eventLocationName,
        businessName: businessName,
        address: businessAddress,
        district: district,
      );
      return resolved?.isExact ?? false;
    }
    return false;
  }

  String? _nonEmpty(String? v) {
    final trimmed = v?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
