import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/constants/business_categories.dart';

part 'business_post.freezed.dart';
part 'business_post.g.dart';

/// İşletme paneli ve ilan düzenleyici için `public.posts` satır modeli.
@freezed
abstract class BusinessPost with _$BusinessPost {
  const BusinessPost._();

  const factory BusinessPost({
    required String id,
    required String businessId,
    required String cityId,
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
    @Default('public') String audience,
    required DateTime createdAt,
  }) = _BusinessPost;

  factory BusinessPost.fromJson(Map<String, dynamic> json) =>
      _$BusinessPostFromJson(json);

  PostType get postType => PostType.fromValue(type);
  PostAudience get audienceEnum => PostAudience.fromValue(audience);
  bool get isMembersOnly => audienceEnum == PostAudience.members;

  bool get isRemoved => status == 'removed';
  bool get isClosed => status == 'closed';
  bool get isExpired => expiresAt.toUtc().isBefore(DateTime.now().toUtc());
  bool get isCurrentlyActive => status == 'active' && !isExpired;

  int get totalActionClicks =>
      whatsappClickCount + callClickCount + directionsClickCount + shareCount;
}
