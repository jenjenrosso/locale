// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'city.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_City _$CityFromJson(Map<String, dynamic> json) => _City(
  id: json['id'] as String,
  name: json['name'] as String,
  districts:
      (json['districts'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  isActive: json['is_active'] as bool? ?? false,
  sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$CityToJson(_City instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'districts': instance.districts,
  'is_active': instance.isActive,
  'sort_order': instance.sortOrder,
};
