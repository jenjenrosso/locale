// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'business.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Business {

 String get id; String? get ownerUserId; String get cityId; String get district; String get name; String get description; String get category; String? get logoUrl; String get phone; String? get whatsappPhone; String? get mapsUrl; String? get instagramHandle; String? get address; String get verificationStatus; String get membershipMode; String? get rejectionReason; DateTime? get approvedAt; DateTime get createdAt;
/// Create a copy of Business
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BusinessCopyWith<Business> get copyWith => _$BusinessCopyWithImpl<Business>(this as Business, _$identity);

  /// Serializes this Business to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Business;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Business&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.ownerUserId, _this.ownerUserId) || other.ownerUserId == _this.ownerUserId)&&(identical(other.cityId, _this.cityId) || other.cityId == _this.cityId)&&(identical(other.district, _this.district) || other.district == _this.district)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.description, _this.description) || other.description == _this.description)&&(identical(other.category, _this.category) || other.category == _this.category)&&(identical(other.logoUrl, _this.logoUrl) || other.logoUrl == _this.logoUrl)&&(identical(other.phone, _this.phone) || other.phone == _this.phone)&&(identical(other.whatsappPhone, _this.whatsappPhone) || other.whatsappPhone == _this.whatsappPhone)&&(identical(other.mapsUrl, _this.mapsUrl) || other.mapsUrl == _this.mapsUrl)&&(identical(other.instagramHandle, _this.instagramHandle) || other.instagramHandle == _this.instagramHandle)&&(identical(other.address, _this.address) || other.address == _this.address)&&(identical(other.verificationStatus, _this.verificationStatus) || other.verificationStatus == _this.verificationStatus)&&(identical(other.membershipMode, _this.membershipMode) || other.membershipMode == _this.membershipMode)&&(identical(other.rejectionReason, _this.rejectionReason) || other.rejectionReason == _this.rejectionReason)&&(identical(other.approvedAt, _this.approvedAt) || other.approvedAt == _this.approvedAt)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Business;
  return Object.hash(runtimeType,_this.id,_this.ownerUserId,_this.cityId,_this.district,_this.name,_this.description,_this.category,_this.logoUrl,_this.phone,_this.whatsappPhone,_this.mapsUrl,_this.instagramHandle,_this.address,_this.verificationStatus,_this.membershipMode,_this.rejectionReason,_this.approvedAt,_this.createdAt);
}

@override
String toString() {
  final _this = this as Business;
  return 'Business(id: ${_this.id}, ownerUserId: ${_this.ownerUserId}, cityId: ${_this.cityId}, district: ${_this.district}, name: ${_this.name}, description: ${_this.description}, category: ${_this.category}, logoUrl: ${_this.logoUrl}, phone: ${_this.phone}, whatsappPhone: ${_this.whatsappPhone}, mapsUrl: ${_this.mapsUrl}, instagramHandle: ${_this.instagramHandle}, address: ${_this.address}, verificationStatus: ${_this.verificationStatus}, membershipMode: ${_this.membershipMode}, rejectionReason: ${_this.rejectionReason}, approvedAt: ${_this.approvedAt}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $BusinessCopyWith<$Res>  {
  factory $BusinessCopyWith(Business value, $Res Function(Business) _then) = _$BusinessCopyWithImpl;
@useResult
$Res call({
 String id, String? ownerUserId, String cityId, String district, String name, String description, String category, String? logoUrl, String phone, String? whatsappPhone, String? mapsUrl, String? instagramHandle, String? address, String verificationStatus, String membershipMode, String? rejectionReason, DateTime? approvedAt, DateTime createdAt
});




}
/// @nodoc
class _$BusinessCopyWithImpl<$Res>
    implements $BusinessCopyWith<$Res> {
  _$BusinessCopyWithImpl(this._self, this._then);

  final Business _self;
  final $Res Function(Business) _then;

/// Create a copy of Business
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? ownerUserId = freezed,Object? cityId = null,Object? district = null,Object? name = null,Object? description = null,Object? category = null,Object? logoUrl = freezed,Object? phone = null,Object? whatsappPhone = freezed,Object? mapsUrl = freezed,Object? instagramHandle = freezed,Object? address = freezed,Object? verificationStatus = null,Object? membershipMode = null,Object? rejectionReason = freezed,Object? approvedAt = freezed,Object? createdAt = null,}) {
  return _then(Business(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,ownerUserId: freezed == ownerUserId ? _self.ownerUserId : ownerUserId // ignore: cast_nullable_to_non_nullable
as String?,cityId: null == cityId ? _self.cityId : cityId // ignore: cast_nullable_to_non_nullable
as String,district: null == district ? _self.district : district // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,logoUrl: freezed == logoUrl ? _self.logoUrl : logoUrl // ignore: cast_nullable_to_non_nullable
as String?,phone: null == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String,whatsappPhone: freezed == whatsappPhone ? _self.whatsappPhone : whatsappPhone // ignore: cast_nullable_to_non_nullable
as String?,mapsUrl: freezed == mapsUrl ? _self.mapsUrl : mapsUrl // ignore: cast_nullable_to_non_nullable
as String?,instagramHandle: freezed == instagramHandle ? _self.instagramHandle : instagramHandle // ignore: cast_nullable_to_non_nullable
as String?,address: freezed == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String?,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,membershipMode: null == membershipMode ? _self.membershipMode : membershipMode // ignore: cast_nullable_to_non_nullable
as String,rejectionReason: freezed == rejectionReason ? _self.rejectionReason : rejectionReason // ignore: cast_nullable_to_non_nullable
as String?,approvedAt: freezed == approvedAt ? _self.approvedAt : approvedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [Business].
extension BusinessPatterns on Business {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Business value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Business() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Business value)  $default,){
final _that = this;
switch (_that) {
case _Business():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Business value)?  $default,){
final _that = this;
switch (_that) {
case _Business() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? ownerUserId,  String cityId,  String district,  String name,  String description,  String category,  String? logoUrl,  String phone,  String? whatsappPhone,  String? mapsUrl,  String? instagramHandle,  String? address,  String verificationStatus,  String membershipMode,  String? rejectionReason,  DateTime? approvedAt,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Business() when $default != null:
return $default(_that.id,_that.ownerUserId,_that.cityId,_that.district,_that.name,_that.description,_that.category,_that.logoUrl,_that.phone,_that.whatsappPhone,_that.mapsUrl,_that.instagramHandle,_that.address,_that.verificationStatus,_that.membershipMode,_that.rejectionReason,_that.approvedAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? ownerUserId,  String cityId,  String district,  String name,  String description,  String category,  String? logoUrl,  String phone,  String? whatsappPhone,  String? mapsUrl,  String? instagramHandle,  String? address,  String verificationStatus,  String membershipMode,  String? rejectionReason,  DateTime? approvedAt,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _Business():
return $default(_that.id,_that.ownerUserId,_that.cityId,_that.district,_that.name,_that.description,_that.category,_that.logoUrl,_that.phone,_that.whatsappPhone,_that.mapsUrl,_that.instagramHandle,_that.address,_that.verificationStatus,_that.membershipMode,_that.rejectionReason,_that.approvedAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? ownerUserId,  String cityId,  String district,  String name,  String description,  String category,  String? logoUrl,  String phone,  String? whatsappPhone,  String? mapsUrl,  String? instagramHandle,  String? address,  String verificationStatus,  String membershipMode,  String? rejectionReason,  DateTime? approvedAt,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _Business() when $default != null:
return $default(_that.id,_that.ownerUserId,_that.cityId,_that.district,_that.name,_that.description,_that.category,_that.logoUrl,_that.phone,_that.whatsappPhone,_that.mapsUrl,_that.instagramHandle,_that.address,_that.verificationStatus,_that.membershipMode,_that.rejectionReason,_that.approvedAt,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Business extends Business {
  const _Business({required this.id, this.ownerUserId, required this.cityId, required this.district, required this.name, this.description = '', required this.category, this.logoUrl, required this.phone, this.whatsappPhone, this.mapsUrl, this.instagramHandle, this.address, this.verificationStatus = 'pending', this.membershipMode = 'open', this.rejectionReason, this.approvedAt, required this.createdAt}): super._();
  factory _Business.fromJson(Map<String, dynamic> json) => _$BusinessFromJson(json);

@override final  String id;
@override final  String? ownerUserId;
@override final  String cityId;
@override final  String district;
@override final  String name;
@override@JsonKey() final  String description;
@override final  String category;
@override final  String? logoUrl;
@override final  String phone;
@override final  String? whatsappPhone;
@override final  String? mapsUrl;
@override final  String? instagramHandle;
@override final  String? address;
@override@JsonKey() final  String verificationStatus;
@override@JsonKey() final  String membershipMode;
@override final  String? rejectionReason;
@override final  DateTime? approvedAt;
@override final  DateTime createdAt;

/// Create a copy of Business
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BusinessCopyWith<_Business> get copyWith => __$BusinessCopyWithImpl<_Business>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BusinessToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Business&&(identical(other.id, id) || other.id == id)&&(identical(other.ownerUserId, ownerUserId) || other.ownerUserId == ownerUserId)&&(identical(other.cityId, cityId) || other.cityId == cityId)&&(identical(other.district, district) || other.district == district)&&(identical(other.name, name) || other.name == name)&&(identical(other.description, description) || other.description == description)&&(identical(other.category, category) || other.category == category)&&(identical(other.logoUrl, logoUrl) || other.logoUrl == logoUrl)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.whatsappPhone, whatsappPhone) || other.whatsappPhone == whatsappPhone)&&(identical(other.mapsUrl, mapsUrl) || other.mapsUrl == mapsUrl)&&(identical(other.instagramHandle, instagramHandle) || other.instagramHandle == instagramHandle)&&(identical(other.address, address) || other.address == address)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.membershipMode, membershipMode) || other.membershipMode == membershipMode)&&(identical(other.rejectionReason, rejectionReason) || other.rejectionReason == rejectionReason)&&(identical(other.approvedAt, approvedAt) || other.approvedAt == approvedAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,ownerUserId,cityId,district,name,description,category,logoUrl,phone,whatsappPhone,mapsUrl,instagramHandle,address,verificationStatus,membershipMode,rejectionReason,approvedAt,createdAt);
}

@override
String toString() {
    return 'Business(id: $id, ownerUserId: $ownerUserId, cityId: $cityId, district: $district, name: $name, description: $description, category: $category, logoUrl: $logoUrl, phone: $phone, whatsappPhone: $whatsappPhone, mapsUrl: $mapsUrl, instagramHandle: $instagramHandle, address: $address, verificationStatus: $verificationStatus, membershipMode: $membershipMode, rejectionReason: $rejectionReason, approvedAt: $approvedAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$BusinessCopyWith<$Res> implements $BusinessCopyWith<$Res> {
  factory _$BusinessCopyWith(_Business value, $Res Function(_Business) _then) = __$BusinessCopyWithImpl;
@override @useResult
$Res call({
 String id, String? ownerUserId, String cityId, String district, String name, String description, String category, String? logoUrl, String phone, String? whatsappPhone, String? mapsUrl, String? instagramHandle, String? address, String verificationStatus, String membershipMode, String? rejectionReason, DateTime? approvedAt, DateTime createdAt
});




}
/// @nodoc
class __$BusinessCopyWithImpl<$Res>
    implements _$BusinessCopyWith<$Res> {
  __$BusinessCopyWithImpl(this._self, this._then);

  final _Business _self;
  final $Res Function(_Business) _then;

/// Create a copy of Business
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? ownerUserId = freezed,Object? cityId = null,Object? district = null,Object? name = null,Object? description = null,Object? category = null,Object? logoUrl = freezed,Object? phone = null,Object? whatsappPhone = freezed,Object? mapsUrl = freezed,Object? instagramHandle = freezed,Object? address = freezed,Object? verificationStatus = null,Object? membershipMode = null,Object? rejectionReason = freezed,Object? approvedAt = freezed,Object? createdAt = null,}) {
  return _then(_Business(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,ownerUserId: freezed == ownerUserId ? _self.ownerUserId : ownerUserId // ignore: cast_nullable_to_non_nullable
as String?,cityId: null == cityId ? _self.cityId : cityId // ignore: cast_nullable_to_non_nullable
as String,district: null == district ? _self.district : district // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,logoUrl: freezed == logoUrl ? _self.logoUrl : logoUrl // ignore: cast_nullable_to_non_nullable
as String?,phone: null == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String,whatsappPhone: freezed == whatsappPhone ? _self.whatsappPhone : whatsappPhone // ignore: cast_nullable_to_non_nullable
as String?,mapsUrl: freezed == mapsUrl ? _self.mapsUrl : mapsUrl // ignore: cast_nullable_to_non_nullable
as String?,instagramHandle: freezed == instagramHandle ? _self.instagramHandle : instagramHandle // ignore: cast_nullable_to_non_nullable
as String?,address: freezed == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String?,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,membershipMode: null == membershipMode ? _self.membershipMode : membershipMode // ignore: cast_nullable_to_non_nullable
as String,rejectionReason: freezed == rejectionReason ? _self.rejectionReason : rejectionReason // ignore: cast_nullable_to_non_nullable
as String?,approvedAt: freezed == approvedAt ? _self.approvedAt : approvedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
