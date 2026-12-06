// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'admin_report.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$AdminReport {

 String get id; String get postId; String? get reporterUserId; String get reason; String get note; String get status; DateTime get createdAt; String get postTitle; String get postType; String get postStatus; String? get postImageUrl; String get postDescription; String get businessId; String get businessName;
/// Create a copy of AdminReport
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AdminReportCopyWith<AdminReport> get copyWith => _$AdminReportCopyWithImpl<AdminReport>(this as AdminReport, _$identity);

  /// Serializes this AdminReport to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as AdminReport;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AdminReport&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.postId, _this.postId) || other.postId == _this.postId)&&(identical(other.reporterUserId, _this.reporterUserId) || other.reporterUserId == _this.reporterUserId)&&(identical(other.reason, _this.reason) || other.reason == _this.reason)&&(identical(other.note, _this.note) || other.note == _this.note)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.postTitle, _this.postTitle) || other.postTitle == _this.postTitle)&&(identical(other.postType, _this.postType) || other.postType == _this.postType)&&(identical(other.postStatus, _this.postStatus) || other.postStatus == _this.postStatus)&&(identical(other.postImageUrl, _this.postImageUrl) || other.postImageUrl == _this.postImageUrl)&&(identical(other.postDescription, _this.postDescription) || other.postDescription == _this.postDescription)&&(identical(other.businessId, _this.businessId) || other.businessId == _this.businessId)&&(identical(other.businessName, _this.businessName) || other.businessName == _this.businessName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as AdminReport;
  return Object.hash(runtimeType,_this.id,_this.postId,_this.reporterUserId,_this.reason,_this.note,_this.status,_this.createdAt,_this.postTitle,_this.postType,_this.postStatus,_this.postImageUrl,_this.postDescription,_this.businessId,_this.businessName);
}

@override
String toString() {
  final _this = this as AdminReport;
  return 'AdminReport(id: ${_this.id}, postId: ${_this.postId}, reporterUserId: ${_this.reporterUserId}, reason: ${_this.reason}, note: ${_this.note}, status: ${_this.status}, createdAt: ${_this.createdAt}, postTitle: ${_this.postTitle}, postType: ${_this.postType}, postStatus: ${_this.postStatus}, postImageUrl: ${_this.postImageUrl}, postDescription: ${_this.postDescription}, businessId: ${_this.businessId}, businessName: ${_this.businessName})';
}


}

/// @nodoc
abstract mixin class $AdminReportCopyWith<$Res>  {
  factory $AdminReportCopyWith(AdminReport value, $Res Function(AdminReport) _then) = _$AdminReportCopyWithImpl;
@useResult
$Res call({
 String id, String postId, String? reporterUserId, String reason, String note, String status, DateTime createdAt, String postTitle, String postType, String postStatus, String? postImageUrl, String postDescription, String businessId, String businessName
});




}
/// @nodoc
class _$AdminReportCopyWithImpl<$Res>
    implements $AdminReportCopyWith<$Res> {
  _$AdminReportCopyWithImpl(this._self, this._then);

  final AdminReport _self;
  final $Res Function(AdminReport) _then;

/// Create a copy of AdminReport
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? postId = null,Object? reporterUserId = freezed,Object? reason = null,Object? note = null,Object? status = null,Object? createdAt = null,Object? postTitle = null,Object? postType = null,Object? postStatus = null,Object? postImageUrl = freezed,Object? postDescription = null,Object? businessId = null,Object? businessName = null,}) {
  return _then(AdminReport(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,postId: null == postId ? _self.postId : postId // ignore: cast_nullable_to_non_nullable
as String,reporterUserId: freezed == reporterUserId ? _self.reporterUserId : reporterUserId // ignore: cast_nullable_to_non_nullable
as String?,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,postTitle: null == postTitle ? _self.postTitle : postTitle // ignore: cast_nullable_to_non_nullable
as String,postType: null == postType ? _self.postType : postType // ignore: cast_nullable_to_non_nullable
as String,postStatus: null == postStatus ? _self.postStatus : postStatus // ignore: cast_nullable_to_non_nullable
as String,postImageUrl: freezed == postImageUrl ? _self.postImageUrl : postImageUrl // ignore: cast_nullable_to_non_nullable
as String?,postDescription: null == postDescription ? _self.postDescription : postDescription // ignore: cast_nullable_to_non_nullable
as String,businessId: null == businessId ? _self.businessId : businessId // ignore: cast_nullable_to_non_nullable
as String,businessName: null == businessName ? _self.businessName : businessName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [AdminReport].
extension AdminReportPatterns on AdminReport {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AdminReport value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AdminReport() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AdminReport value)  $default,){
final _that = this;
switch (_that) {
case _AdminReport():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AdminReport value)?  $default,){
final _that = this;
switch (_that) {
case _AdminReport() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String postId,  String? reporterUserId,  String reason,  String note,  String status,  DateTime createdAt,  String postTitle,  String postType,  String postStatus,  String? postImageUrl,  String postDescription,  String businessId,  String businessName)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AdminReport() when $default != null:
return $default(_that.id,_that.postId,_that.reporterUserId,_that.reason,_that.note,_that.status,_that.createdAt,_that.postTitle,_that.postType,_that.postStatus,_that.postImageUrl,_that.postDescription,_that.businessId,_that.businessName);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String postId,  String? reporterUserId,  String reason,  String note,  String status,  DateTime createdAt,  String postTitle,  String postType,  String postStatus,  String? postImageUrl,  String postDescription,  String businessId,  String businessName)  $default,) {final _that = this;
switch (_that) {
case _AdminReport():
return $default(_that.id,_that.postId,_that.reporterUserId,_that.reason,_that.note,_that.status,_that.createdAt,_that.postTitle,_that.postType,_that.postStatus,_that.postImageUrl,_that.postDescription,_that.businessId,_that.businessName);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String postId,  String? reporterUserId,  String reason,  String note,  String status,  DateTime createdAt,  String postTitle,  String postType,  String postStatus,  String? postImageUrl,  String postDescription,  String businessId,  String businessName)?  $default,) {final _that = this;
switch (_that) {
case _AdminReport() when $default != null:
return $default(_that.id,_that.postId,_that.reporterUserId,_that.reason,_that.note,_that.status,_that.createdAt,_that.postTitle,_that.postType,_that.postStatus,_that.postImageUrl,_that.postDescription,_that.businessId,_that.businessName);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AdminReport extends AdminReport {
  const _AdminReport({required this.id, required this.postId, this.reporterUserId, required this.reason, this.note = '', required this.status, required this.createdAt, required this.postTitle, required this.postType, required this.postStatus, this.postImageUrl, required this.postDescription, required this.businessId, required this.businessName}): super._();
  factory _AdminReport.fromJson(Map<String, dynamic> json) => _$AdminReportFromJson(json);

@override final  String id;
@override final  String postId;
@override final  String? reporterUserId;
@override final  String reason;
@override@JsonKey() final  String note;
@override final  String status;
@override final  DateTime createdAt;
@override final  String postTitle;
@override final  String postType;
@override final  String postStatus;
@override final  String? postImageUrl;
@override final  String postDescription;
@override final  String businessId;
@override final  String businessName;

/// Create a copy of AdminReport
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AdminReportCopyWith<_AdminReport> get copyWith => __$AdminReportCopyWithImpl<_AdminReport>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AdminReportToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AdminReport&&(identical(other.id, id) || other.id == id)&&(identical(other.postId, postId) || other.postId == postId)&&(identical(other.reporterUserId, reporterUserId) || other.reporterUserId == reporterUserId)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.note, note) || other.note == note)&&(identical(other.status, status) || other.status == status)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.postTitle, postTitle) || other.postTitle == postTitle)&&(identical(other.postType, postType) || other.postType == postType)&&(identical(other.postStatus, postStatus) || other.postStatus == postStatus)&&(identical(other.postImageUrl, postImageUrl) || other.postImageUrl == postImageUrl)&&(identical(other.postDescription, postDescription) || other.postDescription == postDescription)&&(identical(other.businessId, businessId) || other.businessId == businessId)&&(identical(other.businessName, businessName) || other.businessName == businessName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,postId,reporterUserId,reason,note,status,createdAt,postTitle,postType,postStatus,postImageUrl,postDescription,businessId,businessName);
}

@override
String toString() {
    return 'AdminReport(id: $id, postId: $postId, reporterUserId: $reporterUserId, reason: $reason, note: $note, status: $status, createdAt: $createdAt, postTitle: $postTitle, postType: $postType, postStatus: $postStatus, postImageUrl: $postImageUrl, postDescription: $postDescription, businessId: $businessId, businessName: $businessName)';
}


}

/// @nodoc
abstract mixin class _$AdminReportCopyWith<$Res> implements $AdminReportCopyWith<$Res> {
  factory _$AdminReportCopyWith(_AdminReport value, $Res Function(_AdminReport) _then) = __$AdminReportCopyWithImpl;
@override @useResult
$Res call({
 String id, String postId, String? reporterUserId, String reason, String note, String status, DateTime createdAt, String postTitle, String postType, String postStatus, String? postImageUrl, String postDescription, String businessId, String businessName
});




}
/// @nodoc
class __$AdminReportCopyWithImpl<$Res>
    implements _$AdminReportCopyWith<$Res> {
  __$AdminReportCopyWithImpl(this._self, this._then);

  final _AdminReport _self;
  final $Res Function(_AdminReport) _then;

/// Create a copy of AdminReport
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? postId = null,Object? reporterUserId = freezed,Object? reason = null,Object? note = null,Object? status = null,Object? createdAt = null,Object? postTitle = null,Object? postType = null,Object? postStatus = null,Object? postImageUrl = freezed,Object? postDescription = null,Object? businessId = null,Object? businessName = null,}) {
  return _then(_AdminReport(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,postId: null == postId ? _self.postId : postId // ignore: cast_nullable_to_non_nullable
as String,reporterUserId: freezed == reporterUserId ? _self.reporterUserId : reporterUserId // ignore: cast_nullable_to_non_nullable
as String?,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,postTitle: null == postTitle ? _self.postTitle : postTitle // ignore: cast_nullable_to_non_nullable
as String,postType: null == postType ? _self.postType : postType // ignore: cast_nullable_to_non_nullable
as String,postStatus: null == postStatus ? _self.postStatus : postStatus // ignore: cast_nullable_to_non_nullable
as String,postImageUrl: freezed == postImageUrl ? _self.postImageUrl : postImageUrl // ignore: cast_nullable_to_non_nullable
as String?,postDescription: null == postDescription ? _self.postDescription : postDescription // ignore: cast_nullable_to_non_nullable
as String,businessId: null == businessId ? _self.businessId : businessId // ignore: cast_nullable_to_non_nullable
as String,businessName: null == businessName ? _self.businessName : businessName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
