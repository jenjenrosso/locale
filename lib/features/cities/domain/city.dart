import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/utils/geo_utils.dart';

part 'city.freezed.dart';
part 'city.g.dart';

@freezed
abstract class City with _$City {
  const City._();

  const factory City({
    required String id,
    required String name,
    int? plateCode,
    @Default(<String>[]) List<String> districts,
    @Default(false) bool isActive,
    @Default(0) int sortOrder,
    double? centerLat,
    double? centerLng,
    double? bboxSouth,
    double? bboxWest,
    double? bboxNorth,
    double? bboxEast,
  }) = _City;

  factory City.fromJson(Map<String, dynamic> json) => _$CityFromJson(json);

  /// Şehrin harita başlangıç merkezi (veritabanı yoksa Türkiye merkezi).
  GeoPoint get centerPoint {
    if (centerLat != null && centerLng != null) {
      return GeoPoint(centerLat!, centerLng!);
    }
    if (id == 'canakkale') return GeoUtils.canakkaleCenter;
    return GeoUtils.turkiyeCenter;
  }

  String get plateLabel =>
      plateCode != null ? plateCode!.toString().padLeft(2, '0') : '';
}
