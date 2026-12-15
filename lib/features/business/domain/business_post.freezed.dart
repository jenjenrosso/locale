// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'business_post.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$BusinessPost {

 String get id; String get businessId; String get cityId; String get district; String get type; String get title; String get description; String? get imageUrl; String get status; DateTime get startsAt; DateTime get expiresAt; DateTime? get eventStartAt; Map<String, dynamic> get meta; int get viewCount; int get whatsappClickCount; int get callClickCount; int get directionsClickCount; int get shareCount; String get audience; DateTime get createdAt;
/// Create a copy of BusinessPost
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BusinessPostCopyWith<BusinessPost> get copyWith => _$BusinessPostCopyWithImpl<BusinessPost>(this as BusinessPost, _$identity);

  /// Serializes this BusinessPost to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as BusinessPost;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BusinessPost&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.businessId, _this.businessId) || other.businessId == _this.businessId)&&(identical(other.cityId, _this.cityId) || other.cityId == _this.cityId)&&(identical(other.district, _this.district) || other.district == _this.district)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.description, _this.description) || other.description == _this.description)&&(identical(other.imageUrl, _this.imageUrl) || other.imageUrl == _this.imageUrl)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.startsAt, _this.startsAt) || other.startsAt == _this.startsAt)&&(identical(other.expiresAt, _this.expiresAt) || other.expiresAt == _this.expiresAt)&&(identical(other.eventStartAt, _this.eventStartAt) || other.eventStartAt == _this.eventStartAt)&&const DeepCollectionEquality().equals(other.meta, _this.meta)&&(identical(other.viewCount, _this.viewCount) || other.viewCount == _this.viewCount)&&(identical(other.whatsappClickCount, _this.whatsappClickCount) || other.whatsappClickCount == _this.whatsappClickCount)&&(identical(other.callClickCount, _this.callClickCount) || other.callClickCount == _this.callClickCount)&&(identical(other.directionsClickCount, _this.directionsClickCount) || other.directionsClickCount == _this.directionsClickCount)&&(identical(other.shareCount, _this.shareCount) || other.shareCount == _this.shareCount)&&(identical(other.audience, _this.audience) || other.audience == _this.audience)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as BusinessPost;
  return Object.hashAll([runtimeType,_this.id,_this.businessId,_this.cityId,_this.district,_this.type,_this.title,_this.description,_this.imageUrl,_this.status,_this.startsAt,_this.expiresAt,_this.eventStartAt,const DeepCollectionEquality().hash(_this.meta),_this.viewCount,_this.whatsappClickCount,_this.callClickCount,_this.directionsClickCount,_this.shareCount,_this.audience,_this.createdAt]);
}

@override
String toString() {
  final _this = this as BusinessPost;
  return 'BusinessPost(id: ${_this.id}, businessId: ${_this.businessId}, cityId: ${_this.cityId}, district: ${_this.district}, type: ${_this.type}, title: ${_this.title}, description: ${_this.description}, imageUrl: ${_this.imageUrl}, status: ${_this.status}, startsAt: ${_this.startsAt}, expiresAt: ${_this.expiresAt}, eventStartAt: ${_this.eventStartAt}, meta: ${_this.meta}, viewCount: ${_this.viewCount}, whatsappClickCount: ${_this.whatsappClickCount}, callClickCount: ${_this.callClickCount}, directionsClickCount: ${_this.directionsClickCount}, shareCount: ${_this.shareCount}, audience: ${_this.audience}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $BusinessPostCopyWith<$Res>  {
  factory $BusinessPostCopyWith(BusinessPost value, $Res Function(BusinessPost) _then) = _$BusinessPostCopyWithImpl;
@useResult
$Res call({
 String id, String businessId, String cityId, String district, String type, String title, String description, String? imageUrl, String status, DateTime startsAt, DateTime expiresAt, DateTime? eventStartAt, Map<String, dynamic> meta, int viewCount, int whatsappClickCount, int callClickCount, int directionsClickCount, int shareCount, String audience, DateTime createdAt
});




}
/// @nodoc
class _$BusinessPostCopyWithImpl<$Res>
    implements $BusinessPostCopyWith<$Res> {
  _$BusinessPostCopyWithImpl(this._self, this._then);

  final BusinessPost _self;
  final $Res Function(BusinessPost) _then;

/// Create a copy of BusinessPost
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? businessId = null,Object? cityId = null,Object? district = null,Object? type = null,Object? title = null,Object? description = null,Object? imageUrl = freezed,Object? status = null,Object? startsAt = null,Object? expiresAt = null,Object? eventStartAt = freezed,Object? meta = null,Object? viewCount = null,Object? whatsappClickCount = null,Object? callClickCount = null,Object? directionsClickCount = null,Object? shareCount = null,Object? audience = null,Object? createdAt = null,}) {
  return _then(BusinessPost(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,businessId: null == businessId ? _self.businessId : businessId // ignore: cast_nullable_to_non_nullable
as String,cityId: null == cityId ? _self.cityId : cityId // ignore: cast_nullable_to_non_nullable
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
as int,audience: null == audience ? _self.audience : audience // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [BusinessPost].
extension BusinessPostPatterns on BusinessPost {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BusinessPost value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BusinessPost() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BusinessPost value)  $default,){
final _that = this;
switch (_that) {
case _BusinessPost():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BusinessPost value)?  $default,){
final _that = this;
switch (_that) {
case _BusinessPost() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String businessId,  String cityId,  String district,  String type,  String title,  String description,  String? imageUrl,  String status,  DateTime startsAt,  DateTime expiresAt,  DateTime? eventStartAt,  Map<String, dynamic> meta,  int viewCount,  int whatsappClickCount,  int callClickCount,  int directionsClickCount,  int shareCount,  String audience,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BusinessPost() when $default != null:
return $default(_that.id,_that.businessId,_that.cityId,_that.district,_that.type,_that.title,_that.description,_that.imageUrl,_that.status,_that.startsAt,_that.expiresAt,_that.eventStartAt,_that.meta,_that.viewCount,_that.whatsappClickCount,_that.callClickCount,_that.directionsClickCount,_that.shareCount,_that.audience,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String businessId,  String cityId,  String district,  String type,  String title,  String description,  String? imageUrl,  String status,  DateTime startsAt,  DateTime expiresAt,  DateTime? eventStartAt,  Map<String, dynamic> meta,  int viewCount,  int whatsappClickCount,  int callClickCount,  int directionsClickCount,  int shareCount,  String audience,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _BusinessPost():
return $default(_that.id,_that.businessId,_that.cityId,_that.district,_that.type,_that.title,_that.description,_that.imageUrl,_that.status,_that.startsAt,_that.expiresAt,_that.eventStartAt,_that.meta,_that.viewCount,_that.whatsappClickCount,_that.callClickCount,_that.directionsClickCount,_that.shareCount,_that.audience,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String businessId,  String cityId,  String district,  String type,  String title,  String description,  String? imageUrl,  String status,  DateTime startsAt,  DateTime expiresAt,  DateTime? eventStartAt,  Map<String, dynamic> meta,  int viewCount,  int whatsappClickCount,  int callClickCount,  int directionsClickCount,  int shareCount,  String audience,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _BusinessPost() when $default != null:
return $default(_that.id,_that.businessId,_that.cityId,_that.district,_that.type,_that.title,_that.description,_that.imageUrl,_that.status,_that.startsAt,_that.expiresAt,_that.eventStartAt,_that.meta,_that.viewCount,_that.whatsappClickCount,_that.callClickCount,_that.directionsClickCount,_that.shareCount,_that.audience,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BusinessPost extends BusinessPost {
  const _BusinessPost({required this.id, required this.businessId, required this.cityId, required this.district, required this.type, required this.title, required this.description, this.imageUrl, required this.status, required this.startsAt, required this.expiresAt, this.eventStartAt,  Map<String, dynamic> meta = const <String, dynamic>{}, this.viewCount = 0, this.whatsappClickCount = 0, this.callClickCount = 0, this.directionsClickCount = 0, this.shareCount = 0, this.audience = 'public', required this.createdAt}): _meta = meta,super._();
  factory _BusinessPost.fromJson(Map<String, dynamic> json) => _$BusinessPostFromJson(json);

@override final  String id;
@override final  String businessId;
@override final  String cityId;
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
@override@JsonKey() final  String audience;
@override final  DateTime createdAt;

/// Create a copy of BusinessPost
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BusinessPostCopyWith<_BusinessPost> get copyWith => __$BusinessPostCopyWithImpl<_BusinessPost>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BusinessPostToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BusinessPost&&(identical(other.id, id) || other.id == id)&&(identical(other.businessId, businessId) || other.businessId == businessId)&&(identical(other.cityId, cityId) || other.cityId == cityId)&&(identical(other.district, district) || other.district == district)&&(identical(other.type, type) || other.type == type)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.imageUrl, imageUrl) || other.imageUrl == imageUrl)&&(identical(other.status, status) || other.status == status)&&(identical(other.startsAt, startsAt) || other.startsAt == startsAt)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt)&&(identical(other.eventStartAt, eventStartAt) || other.eventStartAt == eventStartAt)&&const DeepCollectionEquality().equals(other.meta, _meta)&&(identical(other.viewCount, viewCount) || other.viewCount == viewCount)&&(identical(other.whatsappClickCount, whatsappClickCount) || other.whatsappClickCount == whatsappClickCount)&&(identical(other.callClickCount, callClickCount) || other.callClickCount == callClickCount)&&(identical(other.directionsClickCount, directionsClickCount) || other.directionsClickCount == directionsClickCount)&&(identical(other.shareCount, shareCount) || other.shareCount == shareCount)&&(identical(other.audience, audience) || other.audience == audience)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,id,businessId,cityId,district,type,title,description,imageUrl,status,startsAt,expiresAt,eventStartAt,const DeepCollectionEquality().hash(_meta),viewCount,whatsappClickCount,callClickCount,directionsClickCount,shareCount,audience,createdAt]);
}

@override
String toString() {
    return 'BusinessPost(id: $id, businessId: $businessId, cityId: $cityId, district: $district, type: $type, title: $title, description: $description, imageUrl: $imageUrl, status: $status, startsAt: $startsAt, expiresAt: $expiresAt, eventStartAt: $eventStartAt, meta: $meta, viewCount: $viewCount, whatsappClickCount: $whatsappClickCount, callClickCount: $callClickCount, directionsClickCount: $directionsClickCount, shareCount: $shareCount, audience: $audience, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$BusinessPostCopyWith<$Res> implements $BusinessPostCopyWith<$Res> {
  factory _$BusinessPostCopyWith(_BusinessPost value, $Res Function(_BusinessPost) _then) = __$BusinessPostCopyWithImpl;
@override @useResult
$Res call({
 String id, String businessId, String cityId, String district, String type, String title, String description, String? imageUrl, String status, DateTime startsAt, DateTime expiresAt, DateTime? eventStartAt, Map<String, dynamic> meta, int viewCount, int whatsappClickCount, int callClickCount, int directionsClickCount, int shareCount, String audience, DateTime createdAt
});




}
/// @nodoc
class __$BusinessPostCopyWithImpl<$Res>
    implements _$BusinessPostCopyWith<$Res> {
  __$BusinessPostCopyWithImpl(this._self, this._then);

  final _BusinessPost _self;
  final $Res Function(_BusinessPost) _then;

/// Create a copy of BusinessPost
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? businessId = null,Object? cityId = null,Object? district = null,Object? type = null,Object? title = null,Object? description = null,Object? imageUrl = freezed,Object? status = null,Object? startsAt = null,Object? expiresAt = null,Object? eventStartAt = freezed,Object? meta = null,Object? viewCount = null,Object? whatsappClickCount = null,Object? callClickCount = null,Object? directionsClickCount = null,Object? shareCount = null,Object? audience = null,Object? createdAt = null,}) {
  return _then(_BusinessPost(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,businessId: null == businessId ? _self.businessId : businessId // ignore: cast_nullable_to_non_nullable
as String,cityId: null == cityId ? _self.cityId : cityId // ignore: cast_nullable_to_non_nullable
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
as int,audience: null == audience ? _self.audience : audience // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
