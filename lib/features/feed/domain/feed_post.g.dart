// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'feed_post.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_FeedPost _$FeedPostFromJson(Map<String, dynamic> json) => _FeedPost(
  id: json['id'] as String,
  businessId: json['business_id'] as String,
  cityId: json['city_id'] as String,
  cityName: json['city_name'] as String,
  district: json['district'] as String,
  type: json['type'] as String,
  title: json['title'] as String,
  description: json['description'] as String,
  imageUrl: json['image_url'] as String?,
  status: json['status'] as String,
  startsAt: DateTime.parse(json['starts_at'] as String),
  expiresAt: DateTime.parse(json['expires_at'] as String),
  eventStartAt: json['event_start_at'] == null
      ? null
      : DateTime.parse(json['event_start_at'] as String),
  meta: json['meta'] as Map<String, dynamic>? ?? const <String, dynamic>{},
  viewCount: (json['view_count'] as num?)?.toInt() ?? 0,
  whatsappClickCount: (json['whatsapp_click_count'] as num?)?.toInt() ?? 0,
  callClickCount: (json['call_click_count'] as num?)?.toInt() ?? 0,
  directionsClickCount: (json['directions_click_count'] as num?)?.toInt() ?? 0,
  shareCount: (json['share_count'] as num?)?.toInt() ?? 0,
  createdAt: DateTime.parse(json['created_at'] as String),
  businessName: json['business_name'] as String,
  businessLogoUrl: json['business_logo_url'] as String?,
  businessCategory: json['business_category'] as String,
  businessDistrict: json['business_district'] as String,
  businessPhone: json['business_phone'] as String,
  businessWhatsappPhone: json['business_whatsapp_phone'] as String?,
  businessMapsUrl: json['business_maps_url'] as String?,
  businessInstagramHandle: json['business_instagram_handle'] as String?,
  businessAddress: json['business_address'] as String?,
  audience: json['audience'] as String? ?? 'public',
);

Map<String, dynamic> _$FeedPostToJson(_FeedPost instance) => <String, dynamic>{
  'id': instance.id,
  'business_id': instance.businessId,
  'city_id': instance.cityId,
  'city_name': instance.cityName,
  'district': instance.district,
  'type': instance.type,
  'title': instance.title,
  'description': instance.description,
  'image_url': instance.imageUrl,
  'status': instance.status,
  'starts_at': instance.startsAt.toIso8601String(),
  'expires_at': instance.expiresAt.toIso8601String(),
  'event_start_at': instance.eventStartAt?.toIso8601String(),
  'meta': instance.meta,
  'view_count': instance.viewCount,
  'whatsapp_click_count': instance.whatsappClickCount,
  'call_click_count': instance.callClickCount,
  'directions_click_count': instance.directionsClickCount,
  'share_count': instance.shareCount,
  'created_at': instance.createdAt.toIso8601String(),
  'business_name': instance.businessName,
  'business_logo_url': instance.businessLogoUrl,
  'business_category': instance.businessCategory,
  'business_district': instance.businessDistrict,
  'business_phone': instance.businessPhone,
  'business_whatsapp_phone': instance.businessWhatsappPhone,
  'business_maps_url': instance.businessMapsUrl,
  'business_instagram_handle': instance.businessInstagramHandle,
  'business_address': instance.businessAddress,
  'audience': instance.audience,
};
