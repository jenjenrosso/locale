// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'city.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$City {

 String get id; String get name; int? get plateCode; List<String> get districts; bool get isActive; int get sortOrder; double? get centerLat; double? get centerLng; double? get bboxSouth; double? get bboxWest; double? get bboxNorth; double? get bboxEast;
/// Create a copy of City
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CityCopyWith<City> get copyWith => _$CityCopyWithImpl<City>(this as City, _$identity);

  /// Serializes this City to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as City;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is City&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.plateCode, _this.plateCode) || other.plateCode == _this.plateCode)&&const DeepCollectionEquality().equals(other.districts, _this.districts)&&(identical(other.isActive, _this.isActive) || other.isActive == _this.isActive)&&(identical(other.sortOrder, _this.sortOrder) || other.sortOrder == _this.sortOrder)&&(identical(other.centerLat, _this.centerLat) || other.centerLat == _this.centerLat)&&(identical(other.centerLng, _this.centerLng) || other.centerLng == _this.centerLng)&&(identical(other.bboxSouth, _this.bboxSouth) || other.bboxSouth == _this.bboxSouth)&&(identical(other.bboxWest, _this.bboxWest) || other.bboxWest == _this.bboxWest)&&(identical(other.bboxNorth, _this.bboxNorth) || other.bboxNorth == _this.bboxNorth)&&(identical(other.bboxEast, _this.bboxEast) || other.bboxEast == _this.bboxEast));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as City;
  return Object.hash(runtimeType,_this.id,_this.name,_this.plateCode,const DeepCollectionEquality().hash(_this.districts),_this.isActive,_this.sortOrder,_this.centerLat,_this.centerLng,_this.bboxSouth,_this.bboxWest,_this.bboxNorth,_this.bboxEast);
}

@override
String toString() {
  final _this = this as City;
  return 'City(id: ${_this.id}, name: ${_this.name}, plateCode: ${_this.plateCode}, districts: ${_this.districts}, isActive: ${_this.isActive}, sortOrder: ${_this.sortOrder}, centerLat: ${_this.centerLat}, centerLng: ${_this.centerLng}, bboxSouth: ${_this.bboxSouth}, bboxWest: ${_this.bboxWest}, bboxNorth: ${_this.bboxNorth}, bboxEast: ${_this.bboxEast})';
}


}

/// @nodoc
abstract mixin class $CityCopyWith<$Res>  {
  factory $CityCopyWith(City value, $Res Function(City) _then) = _$CityCopyWithImpl;
@useResult
$Res call({
 String id, String name, int? plateCode, List<String> districts, bool isActive, int sortOrder, double? centerLat, double? centerLng, double? bboxSouth, double? bboxWest, double? bboxNorth, double? bboxEast
});




}
/// @nodoc
class _$CityCopyWithImpl<$Res>
    implements $CityCopyWith<$Res> {
  _$CityCopyWithImpl(this._self, this._then);

  final City _self;
  final $Res Function(City) _then;

/// Create a copy of City
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? plateCode = freezed,Object? districts = null,Object? isActive = null,Object? sortOrder = null,Object? centerLat = freezed,Object? centerLng = freezed,Object? bboxSouth = freezed,Object? bboxWest = freezed,Object? bboxNorth = freezed,Object? bboxEast = freezed,}) {
  return _then(City(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,plateCode: freezed == plateCode ? _self.plateCode : plateCode // ignore: cast_nullable_to_non_nullable
as int?,districts: null == districts ? _self.districts : districts // ignore: cast_nullable_to_non_nullable
as List<String>,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,centerLat: freezed == centerLat ? _self.centerLat : centerLat // ignore: cast_nullable_to_non_nullable
as double?,centerLng: freezed == centerLng ? _self.centerLng : centerLng // ignore: cast_nullable_to_non_nullable
as double?,bboxSouth: freezed == bboxSouth ? _self.bboxSouth : bboxSouth // ignore: cast_nullable_to_non_nullable
as double?,bboxWest: freezed == bboxWest ? _self.bboxWest : bboxWest // ignore: cast_nullable_to_non_nullable
as double?,bboxNorth: freezed == bboxNorth ? _self.bboxNorth : bboxNorth // ignore: cast_nullable_to_non_nullable
as double?,bboxEast: freezed == bboxEast ? _self.bboxEast : bboxEast // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}

}


/// Adds pattern-matching-related methods to [City].
extension CityPatterns on City {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _City value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _City() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _City value)  $default,){
final _that = this;
switch (_that) {
case _City():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _City value)?  $default,){
final _that = this;
switch (_that) {
case _City() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  int? plateCode,  List<String> districts,  bool isActive,  int sortOrder,  double? centerLat,  double? centerLng,  double? bboxSouth,  double? bboxWest,  double? bboxNorth,  double? bboxEast)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _City() when $default != null:
return $default(_that.id,_that.name,_that.plateCode,_that.districts,_that.isActive,_that.sortOrder,_that.centerLat,_that.centerLng,_that.bboxSouth,_that.bboxWest,_that.bboxNorth,_that.bboxEast);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  int? plateCode,  List<String> districts,  bool isActive,  int sortOrder,  double? centerLat,  double? centerLng,  double? bboxSouth,  double? bboxWest,  double? bboxNorth,  double? bboxEast)  $default,) {final _that = this;
switch (_that) {
case _City():
return $default(_that.id,_that.name,_that.plateCode,_that.districts,_that.isActive,_that.sortOrder,_that.centerLat,_that.centerLng,_that.bboxSouth,_that.bboxWest,_that.bboxNorth,_that.bboxEast);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  int? plateCode,  List<String> districts,  bool isActive,  int sortOrder,  double? centerLat,  double? centerLng,  double? bboxSouth,  double? bboxWest,  double? bboxNorth,  double? bboxEast)?  $default,) {final _that = this;
switch (_that) {
case _City() when $default != null:
return $default(_that.id,_that.name,_that.plateCode,_that.districts,_that.isActive,_that.sortOrder,_that.centerLat,_that.centerLng,_that.bboxSouth,_that.bboxWest,_that.bboxNorth,_that.bboxEast);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _City extends City {
  const _City({required this.id, required this.name, this.plateCode,  List<String> districts = const <String>[], this.isActive = false, this.sortOrder = 0, this.centerLat, this.centerLng, this.bboxSouth, this.bboxWest, this.bboxNorth, this.bboxEast}): _districts = districts,super._();
  factory _City.fromJson(Map<String, dynamic> json) => _$CityFromJson(json);

@override final  String id;
@override final  String name;
@override final  int? plateCode;
 final  List<String> _districts;
@override@JsonKey() List<String> get districts {
  if (_districts is EqualUnmodifiableListView) return _districts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_districts);
}

@override@JsonKey() final  bool isActive;
@override@JsonKey() final  int sortOrder;
@override final  double? centerLat;
@override final  double? centerLng;
@override final  double? bboxSouth;
@override final  double? bboxWest;
@override final  double? bboxNorth;
@override final  double? bboxEast;

/// Create a copy of City
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CityCopyWith<_City> get copyWith => __$CityCopyWithImpl<_City>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CityToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _City&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.plateCode, plateCode) || other.plateCode == plateCode)&&const DeepCollectionEquality().equals(other.districts, _districts)&&(identical(other.isActive, isActive) || other.isActive == isActive)&&(identical(other.sortOrder, sortOrder) || other.sortOrder == sortOrder)&&(identical(other.centerLat, centerLat) || other.centerLat == centerLat)&&(identical(other.centerLng, centerLng) || other.centerLng == centerLng)&&(identical(other.bboxSouth, bboxSouth) || other.bboxSouth == bboxSouth)&&(identical(other.bboxWest, bboxWest) || other.bboxWest == bboxWest)&&(identical(other.bboxNorth, bboxNorth) || other.bboxNorth == bboxNorth)&&(identical(other.bboxEast, bboxEast) || other.bboxEast == bboxEast));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,plateCode,const DeepCollectionEquality().hash(_districts),isActive,sortOrder,centerLat,centerLng,bboxSouth,bboxWest,bboxNorth,bboxEast);
}

@override
String toString() {
    return 'City(id: $id, name: $name, plateCode: $plateCode, districts: $districts, isActive: $isActive, sortOrder: $sortOrder, centerLat: $centerLat, centerLng: $centerLng, bboxSouth: $bboxSouth, bboxWest: $bboxWest, bboxNorth: $bboxNorth, bboxEast: $bboxEast)';
}


}

/// @nodoc
abstract mixin class _$CityCopyWith<$Res> implements $CityCopyWith<$Res> {
  factory _$CityCopyWith(_City value, $Res Function(_City) _then) = __$CityCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, int? plateCode, List<String> districts, bool isActive, int sortOrder, double? centerLat, double? centerLng, double? bboxSouth, double? bboxWest, double? bboxNorth, double? bboxEast
});




}
/// @nodoc
class __$CityCopyWithImpl<$Res>
    implements _$CityCopyWith<$Res> {
  __$CityCopyWithImpl(this._self, this._then);

  final _City _self;
  final $Res Function(_City) _then;

/// Create a copy of City
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? plateCode = freezed,Object? districts = null,Object? isActive = null,Object? sortOrder = null,Object? centerLat = freezed,Object? centerLng = freezed,Object? bboxSouth = freezed,Object? bboxWest = freezed,Object? bboxNorth = freezed,Object? bboxEast = freezed,}) {
  return _then(_City(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,plateCode: freezed == plateCode ? _self.plateCode : plateCode // ignore: cast_nullable_to_non_nullable
as int?,districts: null == districts ? _self._districts : districts // ignore: cast_nullable_to_non_nullable
as List<String>,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,centerLat: freezed == centerLat ? _self.centerLat : centerLat // ignore: cast_nullable_to_non_nullable
as double?,centerLng: freezed == centerLng ? _self.centerLng : centerLng // ignore: cast_nullable_to_non_nullable
as double?,bboxSouth: freezed == bboxSouth ? _self.bboxSouth : bboxSouth // ignore: cast_nullable_to_non_nullable
as double?,bboxWest: freezed == bboxWest ? _self.bboxWest : bboxWest // ignore: cast_nullable_to_non_nullable
as double?,bboxNorth: freezed == bboxNorth ? _self.bboxNorth : bboxNorth // ignore: cast_nullable_to_non_nullable
as double?,bboxEast: freezed == bboxEast ? _self.bboxEast : bboxEast // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}


}

// dart format on
