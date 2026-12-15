// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'feed_post.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$FeedPost {

 String get id; String get businessId; String get cityId; String get cityName; String get district; String get type; String get title; String get description; String? get imageUrl; String get status; DateTime get startsAt; DateTime get expiresAt; DateTime? get eventStartAt; Map<String, dynamic> get meta; int get viewCount; int get whatsappClickCount; int get callClickCount; int get directionsClickCount; int get shareCount; DateTime get createdAt; String get businessName; String? get businessLogoUrl; String get businessCategory; String get businessDistrict; String get businessPhone; String? get businessWhatsappPhone; String? get businessMapsUrl; String? get businessInstagramHandle; String? get businessAddress; String get audience;
/// Create a copy of FeedPost
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FeedPostCopyWith<FeedPost> get copyWith => _$FeedPostCopyWithImpl<FeedPost>(this as FeedPost, _$identity);

  /// Serializes this FeedPost to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as FeedPost;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FeedPost&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.businessId, _this.businessId) || other.businessId == _this.businessId)&&(identical(other.cityId, _this.cityId) || other.cityId == _this.cityId)&&(identical(other.cityName, _this.cityName) || other.cityName == _this.cityName)&&(identical(other.district, _this.district) || other.district == _this.district)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.description, _this.description) || other.description == _this.description)&&(identical(other.imageUrl, _this.imageUrl) || other.imageUrl == _this.imageUrl)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.startsAt, _this.startsAt) || other.startsAt == _this.startsAt)&&(identical(other.expiresAt, _this.expiresAt) || other.expiresAt == _this.expiresAt)&&(identical(other.eventStartAt, _this.eventStartAt) || other.eventStartAt == _this.eventStartAt)&&const DeepCollectionEquality().equals(other.meta, _this.meta)&&(identical(other.viewCount, _this.viewCount) || other.viewCount == _this.viewCount)&&(identical(other.whatsappClickCount, _this.whatsappClickCount) || other.whatsappClickCount == _this.whatsappClickCount)&&(identical(other.callClickCount, _this.callClickCount) || other.callClickCount == _this.callClickCount)&&(identical(other.directionsClickCount, _this.directionsClickCount) || other.directionsClickCount == _this.directionsClickCount)&&(identical(other.shareCount, _this.shareCount) || other.shareCount == _this.shareCount)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.businessName, _this.businessName) || other.businessName == _this.businessName)&&(identical(other.businessLogoUrl, _this.businessLogoUrl) || other.businessLogoUrl == _this.businessLogoUrl)&&(identical(other.businessCategory, _this.businessCategory) || other.businessCategory == _this.businessCategory)&&(identical(other.businessDistrict, _this.businessDistrict) || other.businessDistrict == _this.businessDistrict)&&(identical(other.businessPhone, _this.businessPhone) || other.businessPhone == _this.businessPhone)&&(identical(other.businessWhatsappPhone, _this.businessWhatsappPhone) || other.businessWhatsappPhone == _this.businessWhatsappPhone)&&(identical(other.businessMapsUrl, _this.businessMapsUrl) || other.businessMapsUrl == _this.businessMapsUrl)&&(identical(other.businessInstagramHandle, _this.businessInstagramHandle) || other.businessInstagramHandle == _this.businessInstagramHandle)&&(identical(other.businessAddress, _this.businessAddress) || other.businessAddress == _this.businessAddress)&&(identical(other.audience, _this.audience) || other.audience == _this.audience));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as FeedPost;
  return Object.hashAll([runtimeType,_this.id,_this.businessId,_this.cityId,_this.cityName,_this.district,_this.type,_this.title,_this.description,_this.imageUrl,_this.status,_this.startsAt,_this.expiresAt,_this.eventStartAt,const DeepCollectionEquality().hash(_this.meta),_this.viewCount,_this.whatsappClickCount,_this.callClickCount,_this.directionsClickCount,_this.shareCount,_this.createdAt,_this.businessName,_this.businessLogoUrl,_this.businessCategory,_this.businessDistrict,_this.businessPhone,_this.businessWhatsappPhone,_this.businessMapsUrl,_this.businessInstagramHandle,_this.businessAddress,_this.audience]);
}

@override
String toString() {
  final _this = this as FeedPost;
  return 'FeedPost(id: ${_this.id}, businessId: ${_this.businessId}, cityId: ${_this.cityId}, cityName: ${_this.cityName}, district: ${_this.district}, type: ${_this.type}, title: ${_this.title}, description: ${_this.description}, imageUrl: ${_this.imageUrl}, status: ${_this.status}, startsAt: ${_this.startsAt}, expiresAt: ${_this.expiresAt}, eventStartAt: ${_this.eventStartAt}, meta: ${_this.meta}, viewCount: ${_this.viewCount}, whatsappClickCount: ${_this.whatsappClickCount}, callClickCount: ${_this.callClickCount}, directionsClickCount: ${_this.directionsClickCount}, shareCount: ${_this.shareCount}, createdAt: ${_this.createdAt}, businessName: ${_this.businessName}, businessLogoUrl: ${_this.businessLogoUrl}, businessCategory: ${_this.businessCategory}, businessDistrict: ${_this.businessDistrict}, businessPhone: ${_this.businessPhone}, businessWhatsappPhone: ${_this.businessWhatsappPhone}, businessMapsUrl: ${_this.businessMapsUrl}, businessInstagramHandle: ${_this.businessInstagramHandle}, businessAddress: ${_this.businessAddress}, audience: ${_this.audience})';
}


}

/// @nodoc
abstract mixin class $FeedPostCopyWith<$Res>  {
  factory $FeedPostCopyWith(FeedPost value, $Res Function(FeedPost) _then) = _$FeedPostCopyWithImpl;
@useResult
$Res call({
 String id, String businessId, String cityId, String cityName, String district, String type, String title, String description, String? imageUrl, String status, DateTime startsAt, DateTime expiresAt, DateTime? eventStartAt, Map<String, dynamic> meta, int viewCount, int whatsappClickCount, int callClickCount, int directionsClickCount, int shareCount, DateTime createdAt, String businessName, String? businessLogoUrl, String businessCategory, String businessDistrict, String businessPhone, String? businessWhatsappPhone, String? businessMapsUrl, String? businessInstagramHandle, String? businessAddress, String audience
});




}
/// @nodoc
class _$FeedPostCopyWithImpl<$Res>
    implements $FeedPostCopyWith<$Res> {
  _$FeedPostCopyWithImpl(this._self, this._then);

  final FeedPost _self;
  final $Res Function(FeedPost) _then;

/// Create a copy of FeedPost
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? businessId = null,Object? cityId = null,Object? cityName = null,Object? district = null,Object? type = null,Object? title = null,Object? description = null,Object? imageUrl = freezed,Object? status = null,Object? startsAt = null,Object? expiresAt = null,Object? eventStartAt = freezed,Object? meta = null,Object? viewCount = null,Object? whatsappClickCount = null,Object? callClickCount = null,Object? directionsClickCount = null,Object? shareCount = null,Object? createdAt = null,Object? businessName = null,Object? businessLogoUrl = freezed,Object? businessCategory = null,Object? businessDistrict = null,Object? businessPhone = null,Object? businessWhatsappPhone = freezed,Object? businessMapsUrl = freezed,Object? businessInstagramHandle = freezed,Object? businessAddress = freezed,Object? audience = null,}) {
  return _then(FeedPost(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,businessId: null == businessId ? _self.businessId : businessId // ignore: cast_nullable_to_non_nullable
as String,cityId: null == cityId ? _self.cityId : cityId // ignore: cast_nullable_to_non_nullable
as String,cityName: null == cityName ? _self.cityName : cityName // ignore: cast_nullable_to_non_nullable
as String,district: null == district ? _self.district : district // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,imageUrl: freezed == imageUrl ? _self.imageUrl : imageUrl // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,startsAt: null == startsAt ? _self.startsAt : startsAt // ignore: cast_nullable_to_non_nullable
as DateTime,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,eventStartAt: freezed == eventStartAt ? _self.eventStartAt : eventStartAt // ignore: cast_nullable_to_non_nullable
as DateTime?,meta: null == meta ? _self.meta : meta // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,viewCount: null == viewCount ? _self.viewCount : viewCount // ignore: cast_nullable_to_non_nullable
as int,whatsappClickCount: null == whatsappClickCount ? _self.whatsappClickCount : whatsappClickCount // ignore: cast_nullable_to_non_nullable
as int,callClickCount: null == callClickCount ? _self.callClickCount : callClickCount // ignore: cast_nullable_to_non_nullable
as int,directionsClickCount: null == directionsClickCount ? _self.directionsClickCount : directionsClickCount // ignore: cast_nullable_to_non_nullable
as int,shareCount: null == shareCount ? _self.shareCount : shareCount // ignore: cast_nullable_to_non_nullable
as int,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,businessName: null == businessName ? _self.businessName : businessName // ignore: cast_nullable_to_non_nullable
as String,businessLogoUrl: freezed == businessLogoUrl ? _self.businessLogoUrl : businessLogoUrl // ignore: cast_nullable_to_non_nullable
as String?,businessCategory: null == businessCategory ? _self.businessCategory : businessCategory // ignore: cast_nullable_to_non_nullable
as String,businessDistrict: null == businessDistrict ? _self.businessDistrict : businessDistrict // ignore: cast_nullable_to_non_nullable
as String,businessPhone: null == businessPhone ? _self.businessPhone : businessPhone // ignore: cast_nullable_to_non_nullable
as String,businessWhatsappPhone: freezed == businessWhatsappPhone ? _self.businessWhatsappPhone : businessWhatsappPhone // ignore: cast_nullable_to_non_nullable
as String?,businessMapsUrl: freezed == businessMapsUrl ? _self.businessMapsUrl : businessMapsUrl // ignore: cast_nullable_to_non_nullable
as String?,businessInstagramHandle: freezed == businessInstagramHandle ? _self.businessInstagramHandle : businessInstagramHandle // ignore: cast_nullable_to_non_nullable
as String?,businessAddress: freezed == businessAddress ? _self.businessAddress : businessAddress // ignore: cast_nullable_to_non_nullable
as String?,audience: null == audience ? _self.audience : audience // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [FeedPost].
extension FeedPostPatterns on FeedPost {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FeedPost value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FeedPost() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FeedPost value)  $default,){
final _that = this;
switch (_that) {
case _FeedPost():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FeedPost value)?  $default,){
final _that = this;
switch (_that) {
case _FeedPost() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String businessId,  String cityId,  String cityName,  String district,  String type,  String title,  String description,  String? imageUrl,  String status,  DateTime startsAt,  DateTime expiresAt,  DateTime? eventStartAt,  Map<String, dynamic> meta,  int viewCount,  int whatsappClickCount,  int callClickCount,  int directionsClickCount,  int shareCount,  DateTime createdAt,  String businessName,  String? businessLogoUrl,  String businessCategory,  String businessDistrict,  String businessPhone,  String? businessWhatsappPhone,  String? businessMapsUrl,  String? businessInstagramHandle,  String? businessAddress,  String audience)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FeedPost() when $default != null:
return $default(_that.id,_that.businessId,_that.cityId,_that.cityName,_that.district,_that.type,_that.title,_that.description,_that.imageUrl,_that.status,_that.startsAt,_that.expiresAt,_that.eventStartAt,_that.meta,_that.viewCount,_that.whatsappClickCount,_that.callClickCount,_that.directionsClickCount,_that.shareCount,_that.createdAt,_that.businessName,_that.businessLogoUrl,_that.businessCategory,_that.businessDistrict,_that.businessPhone,_that.businessWhatsappPhone,_that.businessMapsUrl,_that.businessInstagramHandle,_that.businessAddress,_that.audience);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String businessId,  String cityId,  String cityName,  String district,  String type,  String title,  String description,  String? imageUrl,  String status,  DateTime startsAt,  DateTime expiresAt,  DateTime? eventStartAt,  Map<String, dynamic> meta,  int viewCount,  int whatsappClickCount,  int callClickCount,  int directionsClickCount,  int shareCount,  DateTime createdAt,  String businessName,  String? businessLogoUrl,  String businessCategory,  String businessDistrict,  String businessPhone,  String? businessWhatsappPhone,  String? businessMapsUrl,  String? businessInstagramHandle,  String? businessAddress,  String audience)  $default,) {final _that = this;
switch (_that) {
case _FeedPost():
return $default(_that.id,_that.businessId,_that.cityId,_that.cityName,_that.district,_that.type,_that.title,_that.description,_that.imageUrl,_that.status,_that.startsAt,_that.expiresAt,_that.eventStartAt,_that.meta,_that.viewCount,_that.whatsappClickCount,_that.callClickCount,_that.directionsClickCount,_that.shareCount,_that.createdAt,_that.businessName,_that.businessLogoUrl,_that.businessCategory,_that.businessDistrict,_that.businessPhone,_that.businessWhatsappPhone,_that.businessMapsUrl,_that.businessInstagramHandle,_that.businessAddress,_that.audience);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String businessId,  String cityId,  String cityName,  String district,  String type,  String title,  String description,  String? imageUrl,  String status,  DateTime startsAt,  DateTime expiresAt,  DateTime? eventStartAt,  Map<String, dynamic> meta,  int viewCount,  int whatsappClickCount,  int callClickCount,  int directionsClickCount,  int shareCount,  DateTime createdAt,  String businessName,  String? businessLogoUrl,  String businessCategory,  String businessDistrict,  String businessPhone,  String? businessWhatsappPhone,  String? businessMapsUrl,  String? businessInstagramHandle,  String? businessAddress,  String audience)?  $default,) {final _that = this;
switch (_that) {
case _FeedPost() when $default != null:
return $default(_that.id,_that.businessId,_that.cityId,_that.cityName,_that.district,_that.type,_that.title,_that.description,_that.imageUrl,_that.status,_that.startsAt,_that.expiresAt,_that.eventStartAt,_that.meta,_that.viewCount,_that.whatsappClickCount,_that.callClickCount,_that.directionsClickCount,_that.shareCount,_that.createdAt,_that.businessName,_that.businessLogoUrl,_that.businessCategory,_that.businessDistrict,_that.businessPhone,_that.businessWhatsappPhone,_that.businessMapsUrl,_that.businessInstagramHandle,_that.businessAddress,_that.audience);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FeedPost extends FeedPost {
  const _FeedPost({required this.id, required this.businessId, required this.cityId, required this.cityName, required this.district, required this.type, required this.title, required this.description, this.imageUrl, required this.status, required this.startsAt, required this.expiresAt, this.eventStartAt,  Map<String, dynamic> meta = const <String, dynamic>{}, this.viewCount = 0, this.whatsappClickCount = 0, this.callClickCount = 0, this.directionsClickCount = 0, this.shareCount = 0, required this.createdAt, required this.businessName, this.businessLogoUrl, required this.businessCategory, required this.businessDistrict, required this.businessPhone, this.businessWhatsappPhone, this.businessMapsUrl, this.businessInstagramHandle, this.businessAddress, this.audience = 'public'}): _meta = meta,super._();
  factory _FeedPost.fromJson(Map<String, dynamic> json) => _$FeedPostFromJson(json);

@override final  String id;
@override final  String businessId;
@override final  String cityId;
@override final  String cityName;
@override final  String district;
@override final  String type;
@override final  String title;
@override final  String description;
@override final  String? imageUrl;
@override final  String status;
@override final  DateTime startsAt;
@override final  DateTime expiresAt;
@override final  DateTime? eventStartAt;
 final  Map<String, dynamic> _meta;
@override@JsonKey() Map<String, dynamic> get meta {
  if (_meta is EqualUnmodifiableMapView) return _meta;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_meta);
}

@override@JsonKey() final  int viewCount;
@override@JsonKey() final  int whatsappClickCount;
@override@JsonKey() final  int callClickCount;
@override@JsonKey() final  int directionsClickCount;
@override@JsonKey() final  int shareCount;
@override final  DateTime createdAt;
@override final  String businessName;
@override final  String? businessLogoUrl;
@override final  String businessCategory;
@override final  String businessDistrict;
@override final  String businessPhone;
@override final  String? businessWhatsappPhone;
@override final  String? businessMapsUrl;
@override final  String? businessInstagramHandle;
@override final  String? businessAddress;
@override@JsonKey() final  String audience;

/// Create a copy of FeedPost
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FeedPostCopyWith<_FeedPost> get copyWith => __$FeedPostCopyWithImpl<_FeedPost>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FeedPostToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FeedPost&&(identical(other.id, id) || other.id == id)&&(identical(other.businessId, businessId) || other.businessId == businessId)&&(identical(other.cityId, cityId) || other.cityId == cityId)&&(identical(other.cityName, cityName) || other.cityName == cityName)&&(identical(other.district, district) || other.district == district)&&(identical(other.type, type) || other.type == type)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.imageUrl, imageUrl) || other.imageUrl == imageUrl)&&(identical(other.status, status) || other.status == status)&&(identical(other.startsAt, startsAt) || other.startsAt == startsAt)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt)&&(identical(other.eventStartAt, eventStartAt) || other.eventStartAt == eventStartAt)&&const DeepCollectionEquality().equals(other.meta, _meta)&&(identical(other.viewCount, viewCount) || other.viewCount == viewCount)&&(identical(other.whatsappClickCount, whatsappClickCount) || other.whatsappClickCount == whatsappClickCount)&&(identical(other.callClickCount, callClickCount) || other.callClickCount == callClickCount)&&(identical(other.directionsClickCount, directionsClickCount) || other.directionsClickCount == directionsClickCount)&&(identical(other.shareCount, shareCount) || other.shareCount == shareCount)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.businessName, businessName) || other.businessName == businessName)&&(identical(other.businessLogoUrl, businessLogoUrl) || other.businessLogoUrl == businessLogoUrl)&&(identical(other.businessCategory, businessCategory) || other.businessCategory == businessCategory)&&(identical(other.businessDistrict, businessDistrict) || other.businessDistrict == businessDistrict)&&(identical(other.businessPhone, businessPhone) || other.businessPhone == businessPhone)&&(identical(other.businessWhatsappPhone, businessWhatsappPhone) || other.businessWhatsappPhone == businessWhatsappPhone)&&(identical(other.businessMapsUrl, businessMapsUrl) || other.businessMapsUrl == businessMapsUrl)&&(identical(other.businessInstagramHandle, businessInstagramHandle) || other.businessInstagramHandle == businessInstagramHandle)&&(identical(other.businessAddress, businessAddress) || other.businessAddress == businessAddress)&&(identical(other.audience, audience) || other.audience == audience));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,id,businessId,cityId,cityName,district,type,title,description,imageUrl,status,startsAt,expiresAt,eventStartAt,const DeepCollectionEquality().hash(_meta),viewCount,whatsappClickCount,callClickCount,directionsClickCount,shareCount,createdAt,businessName,businessLogoUrl,businessCategory,businessDistrict,businessPhone,businessWhatsappPhone,businessMapsUrl,businessInstagramHandle,businessAddress,audience]);
}

@override
String toString() {
    return 'FeedPost(id: $id, businessId: $businessId, cityId: $cityId, cityName: $cityName, district: $district, type: $type, title: $title, description: $description, imageUrl: $imageUrl, status: $status, startsAt: $startsAt, expiresAt: $expiresAt, eventStartAt: $eventStartAt, meta: $meta, viewCount: $viewCount, whatsappClickCount: $whatsappClickCount, callClickCount: $callClickCount, directionsClickCount: $directionsClickCount, shareCount: $shareCount, createdAt: $createdAt, businessName: $businessName, businessLogoUrl: $businessLogoUrl, businessCategory: $businessCategory, businessDistrict: $businessDistrict, businessPhone: $businessPhone, businessWhatsappPhone: $businessWhatsappPhone, businessMapsUrl: $businessMapsUrl, businessInstagramHandle: $businessInstagramHandle, businessAddress: $businessAddress, audience: $audience)';
}


}

/// @nodoc
abstract mixin class _$FeedPostCopyWith<$Res> implements $FeedPostCopyWith<$Res> {
  factory _$FeedPostCopyWith(_FeedPost value, $Res Function(_FeedPost) _then) = __$FeedPostCopyWithImpl;
@override @useResult
$Res call({
 String id, String businessId, String cityId, String cityName, String district, String type, String title, String description, String? imageUrl, String status, DateTime startsAt, DateTime expiresAt, DateTime? eventStartAt, Map<String, dynamic> meta, int viewCount, int whatsappClickCount, int callClickCount, int directionsClickCount, int shareCount, DateTime createdAt, String businessName, String? businessLogoUrl, String businessCategory, String businessDistrict, String businessPhone, String? businessWhatsappPhone, String? businessMapsUrl, String? businessInstagramHandle, String? businessAddress, String audience
});




}
/// @nodoc
class __$FeedPostCopyWithImpl<$Res>
    implements _$FeedPostCopyWith<$Res> {
  __$FeedPostCopyWithImpl(this._self, this._then);

  final _FeedPost _self;
  final $Res Function(_FeedPost) _then;

/// Create a copy of FeedPost
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? businessId = null,Object? cityId = null,Object? cityName = null,Object? district = null,Object? type = null,Object? title = null,Object? description = null,Object? imageUrl = freezed,Object? status = null,Object? startsAt = null,Object? expiresAt = null,Object? eventStartAt = freezed,Object? meta = null,Object? viewCount = null,Object? whatsappClickCount = null,Object? callClickCount = null,Object? directionsClickCount = null,Object? shareCount = null,Object? createdAt = null,Object? businessName = null,Object? businessLogoUrl = freezed,Object? businessCategory = null,Object? businessDistrict = null,Object? businessPhone = null,Object? businessWhatsappPhone = freezed,Object? businessMapsUrl = freezed,Object? businessInstagramHandle = freezed,Object? businessAddress = freezed,Object? audience = null,}) {
  return _then(_FeedPost(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,businessId: null == businessId ? _self.businessId : businessId // ignore: cast_nullable_to_non_nullable
as String,cityId: null == cityId ? _self.cityId : cityId // ignore: cast_nullable_to_non_nullable
as String,cityName: null == cityName ? _self.cityName : cityName // ignore: cast_nullable_to_non_nullable
as String,district: null == district ? _self.district : district // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,imageUrl: freezed == imageUrl ? _self.imageUrl : imageUrl // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,startsAt: null == startsAt ? _self.startsAt : startsAt // ignore: cast_nullable_to_non_nullable
as DateTime,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,eventStartAt: freezed == eventStartAt ? _self.eventStartAt : eventStartAt // ignore: cast_nullable_to_non_nullable
as DateTime?,meta: null == meta ? _self._meta : meta // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,viewCount: null == viewCount ? _self.viewCount : viewCount // ignore: cast_nullable_to_non_nullable
as int,whatsappClickCount: null == whatsappClickCount ? _self.whatsappClickCount : whatsappClickCount // ignore: cast_nullable_to_non_nullable
as int,callClickCount: null == callClickCount ? _self.callClickCount : callClickCount // ignore: cast_nullable_to_non_nullable
as int,directionsClickCount: null == directionsClickCount ? _self.directionsClickCount : directionsClickCount // ignore: cast_nullable_to_non_nullable
as int,shareCount: null == shareCount ? _self.shareCount : shareCount // ignore: cast_nullable_to_non_nullable
as int,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,businessName: null == businessName ? _self.businessName : businessName // ignore: cast_nullable_to_non_nullable
as String,businessLogoUrl: freezed == businessLogoUrl ? _self.businessLogoUrl : businessLogoUrl // ignore: cast_nullable_to_non_nullable
as String?,businessCategory: null == businessCategory ? _self.businessCategory : businessCategory // ignore: cast_nullable_to_non_nullable
as String,businessDistrict: null == businessDistrict ? _self.businessDistrict : businessDistrict // ignore: cast_nullable_to_non_nullable
as String,businessPhone: null == businessPhone ? _self.businessPhone : businessPhone // ignore: cast_nullable_to_non_nullable
as String,businessWhatsappPhone: freezed == businessWhatsappPhone ? _self.businessWhatsappPhone : businessWhatsappPhone // ignore: cast_nullable_to_non_nullable
as String?,businessMapsUrl: freezed == businessMapsUrl ? _self.businessMapsUrl : businessMapsUrl // ignore: cast_nullable_to_non_nullable
as String?,businessInstagramHandle: freezed == businessInstagramHandle ? _self.businessInstagramHandle : businessInstagramHandle // ignore: cast_nullable_to_non_nullable
as String?,businessAddress: freezed == businessAddress ? _self.businessAddress : businessAddress // ignore: cast_nullable_to_non_nullable
as String?,audience: null == audience ? _self.audience : audience // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
