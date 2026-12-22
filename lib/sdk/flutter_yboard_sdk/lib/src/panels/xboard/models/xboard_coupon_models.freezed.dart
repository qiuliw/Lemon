// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'xboard_coupon_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CouponData {

 int? get id; String? get name; String? get code; int? get type; int? get value;@JsonKey(name: 'limit_use') int? get limitUse;@JsonKey(name: 'limit_use_with_user') int? get limitUseWithUser;@JsonKey(name: 'limit_plan_ids') List<String>? get limitPlanIds; dynamic get limitPeriod;@JsonKey(name: 'started_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? get startedAt;@JsonKey(name: 'ended_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? get endedAt;@JsonKey(fromJson: _intToBool, toJson: _boolToInt) bool? get show;@JsonKey(name: 'created_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? get createdAt;@JsonKey(name: 'updated_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? get updatedAt;
/// Create a copy of CouponData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CouponDataCopyWith<CouponData> get copyWith => _$CouponDataCopyWithImpl<CouponData>(this as CouponData, _$identity);

  /// Serializes this CouponData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CouponData;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CouponData&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.code, _this.code) || other.code == _this.code)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.value, _this.value) || other.value == _this.value)&&(identical(other.limitUse, _this.limitUse) || other.limitUse == _this.limitUse)&&(identical(other.limitUseWithUser, _this.limitUseWithUser) || other.limitUseWithUser == _this.limitUseWithUser)&&const DeepCollectionEquality().equals(other.limitPlanIds, _this.limitPlanIds)&&const DeepCollectionEquality().equals(other.limitPeriod, _this.limitPeriod)&&(identical(other.startedAt, _this.startedAt) || other.startedAt == _this.startedAt)&&(identical(other.endedAt, _this.endedAt) || other.endedAt == _this.endedAt)&&(identical(other.show, _this.show) || other.show == _this.show)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CouponData;
  return Object.hash(runtimeType,_this.id,_this.name,_this.code,_this.type,_this.value,_this.limitUse,_this.limitUseWithUser,const DeepCollectionEquality().hash(_this.limitPlanIds),const DeepCollectionEquality().hash(_this.limitPeriod),_this.startedAt,_this.endedAt,_this.show,_this.createdAt,_this.updatedAt);
}

@override
String toString() {
  final _this = this as CouponData;
  return 'CouponData(id: ${_this.id}, name: ${_this.name}, code: ${_this.code}, type: ${_this.type}, value: ${_this.value}, limitUse: ${_this.limitUse}, limitUseWithUser: ${_this.limitUseWithUser}, limitPlanIds: ${_this.limitPlanIds}, limitPeriod: ${_this.limitPeriod}, startedAt: ${_this.startedAt}, endedAt: ${_this.endedAt}, show: ${_this.show}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt})';
}


}

/// @nodoc
abstract mixin class $CouponDataCopyWith<$Res>  {
  factory $CouponDataCopyWith(CouponData value, $Res Function(CouponData) _then) = _$CouponDataCopyWithImpl;
@useResult
$Res call({
 int? id, String? name, String? code, int? type, int? value,@JsonKey(name: 'limit_use') int? limitUse,@JsonKey(name: 'limit_use_with_user') int? limitUseWithUser,@JsonKey(name: 'limit_plan_ids') List<String>? limitPlanIds, dynamic limitPeriod,@JsonKey(name: 'started_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? startedAt,@JsonKey(name: 'ended_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? endedAt,@JsonKey(fromJson: _intToBool, toJson: _boolToInt) bool? show,@JsonKey(name: 'created_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? createdAt,@JsonKey(name: 'updated_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? updatedAt
});




}
/// @nodoc
class _$CouponDataCopyWithImpl<$Res>
    implements $CouponDataCopyWith<$Res> {
  _$CouponDataCopyWithImpl(this._self, this._then);

  final CouponData _self;
  final $Res Function(CouponData) _then;

/// Create a copy of CouponData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? name = freezed,Object? code = freezed,Object? type = freezed,Object? value = freezed,Object? limitUse = freezed,Object? limitUseWithUser = freezed,Object? limitPlanIds = freezed,Object? limitPeriod = freezed,Object? startedAt = freezed,Object? endedAt = freezed,Object? show = freezed,Object? createdAt = freezed,Object? updatedAt = freezed,}) {
  return _then(CouponData(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int?,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,code: freezed == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String?,type: freezed == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as int?,value: freezed == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as int?,limitUse: freezed == limitUse ? _self.limitUse : limitUse // ignore: cast_nullable_to_non_nullable
as int?,limitUseWithUser: freezed == limitUseWithUser ? _self.limitUseWithUser : limitUseWithUser // ignore: cast_nullable_to_non_nullable
as int?,limitPlanIds: freezed == limitPlanIds ? _self.limitPlanIds : limitPlanIds // ignore: cast_nullable_to_non_nullable
as List<String>?,limitPeriod: freezed == limitPeriod ? _self.limitPeriod : limitPeriod // ignore: cast_nullable_to_non_nullable
as dynamic,startedAt: freezed == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,show: freezed == show ? _self.show : show // ignore: cast_nullable_to_non_nullable
as bool?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [CouponData].
extension CouponDataPatterns on CouponData {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CouponData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CouponData() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CouponData value)  $default,){
final _that = this;
switch (_that) {
case _CouponData():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CouponData value)?  $default,){
final _that = this;
switch (_that) {
case _CouponData() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int? id,  String? name,  String? code,  int? type,  int? value, @JsonKey(name: 'limit_use')  int? limitUse, @JsonKey(name: 'limit_use_with_user')  int? limitUseWithUser, @JsonKey(name: 'limit_plan_ids')  List<String>? limitPlanIds,  dynamic limitPeriod, @JsonKey(name: 'started_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? startedAt, @JsonKey(name: 'ended_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? endedAt, @JsonKey(fromJson: _intToBool, toJson: _boolToInt)  bool? show, @JsonKey(name: 'created_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? createdAt, @JsonKey(name: 'updated_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CouponData() when $default != null:
return $default(_that.id,_that.name,_that.code,_that.type,_that.value,_that.limitUse,_that.limitUseWithUser,_that.limitPlanIds,_that.limitPeriod,_that.startedAt,_that.endedAt,_that.show,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int? id,  String? name,  String? code,  int? type,  int? value, @JsonKey(name: 'limit_use')  int? limitUse, @JsonKey(name: 'limit_use_with_user')  int? limitUseWithUser, @JsonKey(name: 'limit_plan_ids')  List<String>? limitPlanIds,  dynamic limitPeriod, @JsonKey(name: 'started_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? startedAt, @JsonKey(name: 'ended_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? endedAt, @JsonKey(fromJson: _intToBool, toJson: _boolToInt)  bool? show, @JsonKey(name: 'created_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? createdAt, @JsonKey(name: 'updated_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? updatedAt)  $default,) {final _that = this;
switch (_that) {
case _CouponData():
return $default(_that.id,_that.name,_that.code,_that.type,_that.value,_that.limitUse,_that.limitUseWithUser,_that.limitPlanIds,_that.limitPeriod,_that.startedAt,_that.endedAt,_that.show,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int? id,  String? name,  String? code,  int? type,  int? value, @JsonKey(name: 'limit_use')  int? limitUse, @JsonKey(name: 'limit_use_with_user')  int? limitUseWithUser, @JsonKey(name: 'limit_plan_ids')  List<String>? limitPlanIds,  dynamic limitPeriod, @JsonKey(name: 'started_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? startedAt, @JsonKey(name: 'ended_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? endedAt, @JsonKey(fromJson: _intToBool, toJson: _boolToInt)  bool? show, @JsonKey(name: 'created_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? createdAt, @JsonKey(name: 'updated_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp)  DateTime? updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _CouponData() when $default != null:
return $default(_that.id,_that.name,_that.code,_that.type,_that.value,_that.limitUse,_that.limitUseWithUser,_that.limitPlanIds,_that.limitPeriod,_that.startedAt,_that.endedAt,_that.show,_that.createdAt,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CouponData implements CouponData {
  const _CouponData({this.id, this.name, this.code, this.type, this.value, @JsonKey(name: 'limit_use') this.limitUse, @JsonKey(name: 'limit_use_with_user') this.limitUseWithUser, @JsonKey(name: 'limit_plan_ids')  List<String>? limitPlanIds, this.limitPeriod, @JsonKey(name: 'started_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) this.startedAt, @JsonKey(name: 'ended_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) this.endedAt, @JsonKey(fromJson: _intToBool, toJson: _boolToInt) this.show, @JsonKey(name: 'created_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) this.createdAt, @JsonKey(name: 'updated_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) this.updatedAt}): _limitPlanIds = limitPlanIds;
  factory _CouponData.fromJson(Map<String, dynamic> json) => _$CouponDataFromJson(json);

@override final  int? id;
@override final  String? name;
@override final  String? code;
@override final  int? type;
@override final  int? value;
@override@JsonKey(name: 'limit_use') final  int? limitUse;
@override@JsonKey(name: 'limit_use_with_user') final  int? limitUseWithUser;
 final  List<String>? _limitPlanIds;
@override@JsonKey(name: 'limit_plan_ids') List<String>? get limitPlanIds {
  final value = _limitPlanIds;
  if (value == null) return null;
  if (_limitPlanIds is EqualUnmodifiableListView) return _limitPlanIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

@override final  dynamic limitPeriod;
@override@JsonKey(name: 'started_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) final  DateTime? startedAt;
@override@JsonKey(name: 'ended_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) final  DateTime? endedAt;
@override@JsonKey(fromJson: _intToBool, toJson: _boolToInt) final  bool? show;
@override@JsonKey(name: 'created_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) final  DateTime? createdAt;
@override@JsonKey(name: 'updated_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) final  DateTime? updatedAt;

/// Create a copy of CouponData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CouponDataCopyWith<_CouponData> get copyWith => __$CouponDataCopyWithImpl<_CouponData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CouponDataToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CouponData&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.code, code) || other.code == code)&&(identical(other.type, type) || other.type == type)&&(identical(other.value, value) || other.value == value)&&(identical(other.limitUse, limitUse) || other.limitUse == limitUse)&&(identical(other.limitUseWithUser, limitUseWithUser) || other.limitUseWithUser == limitUseWithUser)&&const DeepCollectionEquality().equals(other.limitPlanIds, _limitPlanIds)&&const DeepCollectionEquality().equals(other.limitPeriod, limitPeriod)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.endedAt, endedAt) || other.endedAt == endedAt)&&(identical(other.show, show) || other.show == show)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,code,type,value,limitUse,limitUseWithUser,const DeepCollectionEquality().hash(_limitPlanIds),const DeepCollectionEquality().hash(limitPeriod),startedAt,endedAt,show,createdAt,updatedAt);
}

@override
String toString() {
    return 'CouponData(id: $id, name: $name, code: $code, type: $type, value: $value, limitUse: $limitUse, limitUseWithUser: $limitUseWithUser, limitPlanIds: $limitPlanIds, limitPeriod: $limitPeriod, startedAt: $startedAt, endedAt: $endedAt, show: $show, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$CouponDataCopyWith<$Res> implements $CouponDataCopyWith<$Res> {
  factory _$CouponDataCopyWith(_CouponData value, $Res Function(_CouponData) _then) = __$CouponDataCopyWithImpl;
@override @useResult
$Res call({
 int? id, String? name, String? code, int? type, int? value,@JsonKey(name: 'limit_use') int? limitUse,@JsonKey(name: 'limit_use_with_user') int? limitUseWithUser,@JsonKey(name: 'limit_plan_ids') List<String>? limitPlanIds, dynamic limitPeriod,@JsonKey(name: 'started_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? startedAt,@JsonKey(name: 'ended_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? endedAt,@JsonKey(fromJson: _intToBool, toJson: _boolToInt) bool? show,@JsonKey(name: 'created_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? createdAt,@JsonKey(name: 'updated_at', fromJson: _fromUnixTimestamp, toJson: _toUnixTimestamp) DateTime? updatedAt
});




}
/// @nodoc
class __$CouponDataCopyWithImpl<$Res>
    implements _$CouponDataCopyWith<$Res> {
  __$CouponDataCopyWithImpl(this._self, this._then);

  final _CouponData _self;
  final $Res Function(_CouponData) _then;

/// Create a copy of CouponData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? name = freezed,Object? code = freezed,Object? type = freezed,Object? value = freezed,Object? limitUse = freezed,Object? limitUseWithUser = freezed,Object? limitPlanIds = freezed,Object? limitPeriod = freezed,Object? startedAt = freezed,Object? endedAt = freezed,Object? show = freezed,Object? createdAt = freezed,Object? updatedAt = freezed,}) {
  return _then(_CouponData(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int?,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,code: freezed == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String?,type: freezed == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as int?,value: freezed == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as int?,limitUse: freezed == limitUse ? _self.limitUse : limitUse // ignore: cast_nullable_to_non_nullable
as int?,limitUseWithUser: freezed == limitUseWithUser ? _self.limitUseWithUser : limitUseWithUser // ignore: cast_nullable_to_non_nullable
as int?,limitPlanIds: freezed == limitPlanIds ? _self._limitPlanIds : limitPlanIds // ignore: cast_nullable_to_non_nullable
as List<String>?,limitPeriod: freezed == limitPeriod ? _self.limitPeriod : limitPeriod // ignore: cast_nullable_to_non_nullable
as dynamic,startedAt: freezed == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,show: freezed == show ? _self.show : show // ignore: cast_nullable_to_non_nullable
as bool?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}


/// @nodoc
mixin _$CouponResponse {

 bool get success; String? get message; CouponData? get data; Map<String, dynamic>? get errors;
/// Create a copy of CouponResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CouponResponseCopyWith<CouponResponse> get copyWith => _$CouponResponseCopyWithImpl<CouponResponse>(this as CouponResponse, _$identity);

  /// Serializes this CouponResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CouponResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CouponResponse&&(identical(other.success, _this.success) || other.success == _this.success)&&(identical(other.message, _this.message) || other.message == _this.message)&&(identical(other.data, _this.data) || other.data == _this.data)&&const DeepCollectionEquality().equals(other.errors, _this.errors));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CouponResponse;
  return Object.hash(runtimeType,_this.success,_this.message,_this.data,const DeepCollectionEquality().hash(_this.errors));
}

@override
String toString() {
  final _this = this as CouponResponse;
  return 'CouponResponse(success: ${_this.success}, message: ${_this.message}, data: ${_this.data}, errors: ${_this.errors})';
}


}

/// @nodoc
abstract mixin class $CouponResponseCopyWith<$Res>  {
  factory $CouponResponseCopyWith(CouponResponse value, $Res Function(CouponResponse) _then) = _$CouponResponseCopyWithImpl;
@useResult
$Res call({
 bool success, String? message, CouponData? data, Map<String, dynamic>? errors
});


$CouponDataCopyWith<$Res>? get data;

}
/// @nodoc
class _$CouponResponseCopyWithImpl<$Res>
    implements $CouponResponseCopyWith<$Res> {
  _$CouponResponseCopyWithImpl(this._self, this._then);

  final CouponResponse _self;
  final $Res Function(CouponResponse) _then;

/// Create a copy of CouponResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? success = null,Object? message = freezed,Object? data = freezed,Object? errors = freezed,}) {
  return _then(CouponResponse(
success: null == success ? _self.success : success // ignore: cast_nullable_to_non_nullable
as bool,message: freezed == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String?,data: freezed == data ? _self.data : data // ignore: cast_nullable_to_non_nullable
as CouponData?,errors: freezed == errors ? _self.errors : errors // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,
  ));
}
/// Create a copy of CouponResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CouponDataCopyWith<$Res>? get data {
    if (_self.data == null) {
    return null;
  }

  return $CouponDataCopyWith<$Res>(_self.data!, (value) {
    return _then(_self.copyWith(data: value));
  });
}
}


/// Adds pattern-matching-related methods to [CouponResponse].
extension CouponResponsePatterns on CouponResponse {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CouponResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CouponResponse() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CouponResponse value)  $default,){
final _that = this;
switch (_that) {
case _CouponResponse():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CouponResponse value)?  $default,){
final _that = this;
switch (_that) {
case _CouponResponse() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool success,  String? message,  CouponData? data,  Map<String, dynamic>? errors)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CouponResponse() when $default != null:
return $default(_that.success,_that.message,_that.data,_that.errors);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool success,  String? message,  CouponData? data,  Map<String, dynamic>? errors)  $default,) {final _that = this;
switch (_that) {
case _CouponResponse():
return $default(_that.success,_that.message,_that.data,_that.errors);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool success,  String? message,  CouponData? data,  Map<String, dynamic>? errors)?  $default,) {final _that = this;
switch (_that) {
case _CouponResponse() when $default != null:
return $default(_that.success,_that.message,_that.data,_that.errors);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CouponResponse implements CouponResponse {
  const _CouponResponse({required this.success, this.message, this.data,  Map<String, dynamic>? errors}): _errors = errors;
  factory _CouponResponse.fromJson(Map<String, dynamic> json) => _$CouponResponseFromJson(json);

@override final  bool success;
@override final  String? message;
@override final  CouponData? data;
 final  Map<String, dynamic>? _errors;
@override Map<String, dynamic>? get errors {
  final value = _errors;
  if (value == null) return null;
  if (_errors is EqualUnmodifiableMapView) return _errors;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}


/// Create a copy of CouponResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CouponResponseCopyWith<_CouponResponse> get copyWith => __$CouponResponseCopyWithImpl<_CouponResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CouponResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CouponResponse&&(identical(other.success, success) || other.success == success)&&(identical(other.message, message) || other.message == message)&&(identical(other.data, data) || other.data == data)&&const DeepCollectionEquality().equals(other.errors, _errors));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,success,message,data,const DeepCollectionEquality().hash(_errors));
}

@override
String toString() {
    return 'CouponResponse(success: $success, message: $message, data: $data, errors: $errors)';
}


}

/// @nodoc
abstract mixin class _$CouponResponseCopyWith<$Res> implements $CouponResponseCopyWith<$Res> {
  factory _$CouponResponseCopyWith(_CouponResponse value, $Res Function(_CouponResponse) _then) = __$CouponResponseCopyWithImpl;
@override @useResult
$Res call({
 bool success, String? message, CouponData? data, Map<String, dynamic>? errors
});


@override $CouponDataCopyWith<$Res>? get data;

}
/// @nodoc
class __$CouponResponseCopyWithImpl<$Res>
    implements _$CouponResponseCopyWith<$Res> {
  __$CouponResponseCopyWithImpl(this._self, this._then);

  final _CouponResponse _self;
  final $Res Function(_CouponResponse) _then;

/// Create a copy of CouponResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? success = null,Object? message = freezed,Object? data = freezed,Object? errors = freezed,}) {
  return _then(_CouponResponse(
success: null == success ? _self.success : success // ignore: cast_nullable_to_non_nullable
as bool,message: freezed == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String?,data: freezed == data ? _self.data : data // ignore: cast_nullable_to_non_nullable
as CouponData?,errors: freezed == errors ? _self._errors : errors // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,
  ));
}

/// Create a copy of CouponResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CouponDataCopyWith<$Res>? get data {
    if (_self.data == null) {
    return null;
  }

  return $CouponDataCopyWith<$Res>(_self.data!, (value) {
    return _then(_self.copyWith(data: value));
  });
}
}

// dart format on
