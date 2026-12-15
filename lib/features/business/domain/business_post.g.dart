// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'business_post.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_BusinessPost _$BusinessPostFromJson(Map<String, dynamic> json) =>
    _BusinessPost(
      id: json['id'] as String,
      businessId: json['business_id'] as String,
      cityId: json['city_id'] as String,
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
      directionsClickCount:
          (json['directions_click_count'] as num?)?.toInt() ?? 0,
      shareCount: (json['share_count'] as num?)?.toInt() ?? 0,
      audience: json['audience'] as String? ?? 'public',
      createdAt: DateTime.parse(json['created_at'] as String),
    );

Map<String, dynamic> _$BusinessPostToJson(_BusinessPost instance) =>
    <String, dynamic>{
      'id': instance.id,
      'business_id': instance.businessId,
      'city_id': instance.cityId,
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
      'audience': instance.audience,
      'created_at': instance.createdAt.toIso8601String(),
    };
