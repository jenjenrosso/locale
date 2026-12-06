import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/constants/business_categories.dart';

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
  }) = _FeedPost;

  factory FeedPost.fromJson(Map<String, dynamic> json) =>
      _$FeedPostFromJson(json);

  PostType get postType => PostType.fromValue(type);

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

  String? _nonEmpty(String? v) {
    final trimmed = v?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
