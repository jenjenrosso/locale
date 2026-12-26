// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'city.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_City _$CityFromJson(Map<String, dynamic> json) => _City(
  id: json['id'] as String,
  name: json['name'] as String,
  plateCode: (json['plate_code'] as num?)?.toInt(),
  districts:
      (json['districts'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  isActive: json['is_active'] as bool? ?? false,
  sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
  centerLat: (json['center_lat'] as num?)?.toDouble(),
  centerLng: (json['center_lng'] as num?)?.toDouble(),
  bboxSouth: (json['bbox_south'] as num?)?.toDouble(),
  bboxWest: (json['bbox_west'] as num?)?.toDouble(),
  bboxNorth: (json['bbox_north'] as num?)?.toDouble(),
  bboxEast: (json['bbox_east'] as num?)?.toDouble(),
);

Map<String, dynamic> _$CityToJson(_City instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'plate_code': instance.plateCode,
  'districts': instance.districts,
  'is_active': instance.isActive,
  'sort_order': instance.sortOrder,
  'center_lat': instance.centerLat,
  'center_lng': instance.centerLng,
  'bbox_south': instance.bboxSouth,
  'bbox_west': instance.bboxWest,
  'bbox_north': instance.bboxNorth,
  'bbox_east': instance.bboxEast,
};
