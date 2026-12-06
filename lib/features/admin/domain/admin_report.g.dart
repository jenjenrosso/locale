// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'admin_report.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_AdminReport _$AdminReportFromJson(Map<String, dynamic> json) => _AdminReport(
  id: json['id'] as String,
  postId: json['post_id'] as String,
  reporterUserId: json['reporter_user_id'] as String?,
  reason: json['reason'] as String,
  note: json['note'] as String? ?? '',
  status: json['status'] as String,
  createdAt: DateTime.parse(json['created_at'] as String),
  postTitle: json['post_title'] as String,
  postType: json['post_type'] as String,
  postStatus: json['post_status'] as String,
  postImageUrl: json['post_image_url'] as String?,
  postDescription: json['post_description'] as String,
  businessId: json['business_id'] as String,
  businessName: json['business_name'] as String,
);

Map<String, dynamic> _$AdminReportToJson(_AdminReport instance) =>
    <String, dynamic>{
      'id': instance.id,
      'post_id': instance.postId,
      'reporter_user_id': instance.reporterUserId,
      'reason': instance.reason,
      'note': instance.note,
      'status': instance.status,
      'created_at': instance.createdAt.toIso8601String(),
      'post_title': instance.postTitle,
      'post_type': instance.postType,
      'post_status': instance.postStatus,
      'post_image_url': instance.postImageUrl,
      'post_description': instance.postDescription,
      'business_id': instance.businessId,
      'business_name': instance.businessName,
    };
