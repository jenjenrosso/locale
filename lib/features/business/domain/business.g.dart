// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'business.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Business _$BusinessFromJson(Map<String, dynamic> json) => _Business(
  id: json['id'] as String,
  ownerUserId: json['owner_user_id'] as String?,
  cityId: json['city_id'] as String,
  district: json['district'] as String,
  name: json['name'] as String,
  description: json['description'] as String? ?? '',
  category: json['category'] as String,
  logoUrl: json['logo_url'] as String?,
  phone: json['phone'] as String,
  whatsappPhone: json['whatsapp_phone'] as String?,
  mapsUrl: json['maps_url'] as String?,
  instagramHandle: json['instagram_handle'] as String?,
  address: json['address'] as String?,
  verificationStatus: json['verification_status'] as String? ?? 'pending',
  membershipMode: json['membership_mode'] as String? ?? 'open',
  rejectionReason: json['rejection_reason'] as String?,
  approvedAt: json['approved_at'] == null
      ? null
      : DateTime.parse(json['approved_at'] as String),
  createdAt: DateTime.parse(json['created_at'] as String),
);

Map<String, dynamic> _$BusinessToJson(_Business instance) => <String, dynamic>{
  'id': instance.id,
  'owner_user_id': instance.ownerUserId,
  'city_id': instance.cityId,
  'district': instance.district,
  'name': instance.name,
  'description': instance.description,
  'category': instance.category,
  'logo_url': instance.logoUrl,
  'phone': instance.phone,
  'whatsapp_phone': instance.whatsappPhone,
  'maps_url': instance.mapsUrl,
  'instagram_handle': instance.instagramHandle,
  'address': instance.address,
  'verification_status': instance.verificationStatus,
  'membership_mode': instance.membershipMode,
  'rejection_reason': instance.rejectionReason,
  'approved_at': instance.approvedAt?.toIso8601String(),
  'created_at': instance.createdAt.toIso8601String(),
};
