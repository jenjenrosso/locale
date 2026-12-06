import 'package:freezed_annotation/freezed_annotation.dart';

part 'city.freezed.dart';
part 'city.g.dart';

@freezed
abstract class City with _$City {
  const factory City({
    required String id,
    required String name,
    @Default(<String>[]) List<String> districts,
    @Default(false) bool isActive,
    @Default(0) int sortOrder,
  }) = _City;

  factory City.fromJson(Map<String, dynamic> json) => _$CityFromJson(json);
}
