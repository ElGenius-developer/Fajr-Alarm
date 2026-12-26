// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'alarm_state_entity.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AlarmStateEntity {

 AlarmStatus get status; DateTime? get scheduledAt; Prayer get prayer; AlarmStrictness get strictness; bool get isDryRun; bool get snoozeUsed; int get remainingEmergencyOverrides; int get relentlessCycleCount; List<DueOccurrence> get merged;
/// Create a copy of AlarmStateEntity
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AlarmStateEntityCopyWith<AlarmStateEntity> get copyWith => _$AlarmStateEntityCopyWithImpl<AlarmStateEntity>(this as AlarmStateEntity, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AlarmStateEntity;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AlarmStateEntity&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.scheduledAt, _this.scheduledAt) || other.scheduledAt == _this.scheduledAt)&&(identical(other.prayer, _this.prayer) || other.prayer == _this.prayer)&&(identical(other.strictness, _this.strictness) || other.strictness == _this.strictness)&&(identical(other.isDryRun, _this.isDryRun) || other.isDryRun == _this.isDryRun)&&(identical(other.snoozeUsed, _this.snoozeUsed) || other.snoozeUsed == _this.snoozeUsed)&&(identical(other.remainingEmergencyOverrides, _this.remainingEmergencyOverrides) || other.remainingEmergencyOverrides == _this.remainingEmergencyOverrides)&&(identical(other.relentlessCycleCount, _this.relentlessCycleCount) || other.relentlessCycleCount == _this.relentlessCycleCount)&&const DeepCollectionEquality().equals(other.merged, _this.merged));
}


@override
int get hashCode {
  final _this = this as AlarmStateEntity;
  return Object.hash(runtimeType,_this.status,_this.scheduledAt,_this.prayer,_this.strictness,_this.isDryRun,_this.snoozeUsed,_this.remainingEmergencyOverrides,_this.relentlessCycleCount,const DeepCollectionEquality().hash(_this.merged));
}

@override
String toString() {
  final _this = this as AlarmStateEntity;
  return 'AlarmStateEntity(status: ${_this.status}, scheduledAt: ${_this.scheduledAt}, prayer: ${_this.prayer}, strictness: ${_this.strictness}, isDryRun: ${_this.isDryRun}, snoozeUsed: ${_this.snoozeUsed}, remainingEmergencyOverrides: ${_this.remainingEmergencyOverrides}, relentlessCycleCount: ${_this.relentlessCycleCount}, merged: ${_this.merged})';
}


}

/// @nodoc
abstract mixin class $AlarmStateEntityCopyWith<$Res>  {
  factory $AlarmStateEntityCopyWith(AlarmStateEntity value, $Res Function(AlarmStateEntity) _then) = _$AlarmStateEntityCopyWithImpl;
@useResult
$Res call({
 AlarmStatus status, DateTime? scheduledAt, Prayer prayer, AlarmStrictness strictness, bool isDryRun, bool snoozeUsed, int remainingEmergencyOverrides, int relentlessCycleCount, List<DueOccurrence> merged
});




}
/// @nodoc
class _$AlarmStateEntityCopyWithImpl<$Res>
    implements $AlarmStateEntityCopyWith<$Res> {
  _$AlarmStateEntityCopyWithImpl(this._self, this._then);

  final AlarmStateEntity _self;
  final $Res Function(AlarmStateEntity) _then;

/// Create a copy of AlarmStateEntity
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? status = null,Object? scheduledAt = freezed,Object? prayer = null,Object? strictness = null,Object? isDryRun = null,Object? snoozeUsed = null,Object? remainingEmergencyOverrides = null,Object? relentlessCycleCount = null,Object? merged = null,}) {
  return _then(AlarmStateEntity(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as AlarmStatus,scheduledAt: freezed == scheduledAt ? _self.scheduledAt : scheduledAt // ignore: cast_nullable_to_non_nullable
as DateTime?,prayer: null == prayer ? _self.prayer : prayer // ignore: cast_nullable_to_non_nullable
as Prayer,strictness: null == strictness ? _self.strictness : strictness // ignore: cast_nullable_to_non_nullable
as AlarmStrictness,isDryRun: null == isDryRun ? _self.isDryRun : isDryRun // ignore: cast_nullable_to_non_nullable
as bool,snoozeUsed: null == snoozeUsed ? _self.snoozeUsed : snoozeUsed // ignore: cast_nullable_to_non_nullable
as bool,remainingEmergencyOverrides: null == remainingEmergencyOverrides ? _self.remainingEmergencyOverrides : remainingEmergencyOverrides // ignore: cast_nullable_to_non_nullable
as int,relentlessCycleCount: null == relentlessCycleCount ? _self.relentlessCycleCount : relentlessCycleCount // ignore: cast_nullable_to_non_nullable
as int,merged: null == merged ? _self.merged : merged // ignore: cast_nullable_to_non_nullable
as List<DueOccurrence>,
  ));
}

}


/// Adds pattern-matching-related methods to [AlarmStateEntity].
extension AlarmStateEntityPatterns on AlarmStateEntity {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AlarmStateEntity value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AlarmStateEntity() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AlarmStateEntity value)  $default,){
final _that = this;
switch (_that) {
case _AlarmStateEntity():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AlarmStateEntity value)?  $default,){
final _that = this;
switch (_that) {
case _AlarmStateEntity() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( AlarmStatus status,  DateTime? scheduledAt,  Prayer prayer,  AlarmStrictness strictness,  bool isDryRun,  bool snoozeUsed,  int remainingEmergencyOverrides,  int relentlessCycleCount,  List<DueOccurrence> merged)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AlarmStateEntity() when $default != null:
return $default(_that.status,_that.scheduledAt,_that.prayer,_that.strictness,_that.isDryRun,_that.snoozeUsed,_that.remainingEmergencyOverrides,_that.relentlessCycleCount,_that.merged);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( AlarmStatus status,  DateTime? scheduledAt,  Prayer prayer,  AlarmStrictness strictness,  bool isDryRun,  bool snoozeUsed,  int remainingEmergencyOverrides,  int relentlessCycleCount,  List<DueOccurrence> merged)  $default,) {final _that = this;
switch (_that) {
case _AlarmStateEntity():
return $default(_that.status,_that.scheduledAt,_that.prayer,_that.strictness,_that.isDryRun,_that.snoozeUsed,_that.remainingEmergencyOverrides,_that.relentlessCycleCount,_that.merged);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( AlarmStatus status,  DateTime? scheduledAt,  Prayer prayer,  AlarmStrictness strictness,  bool isDryRun,  bool snoozeUsed,  int remainingEmergencyOverrides,  int relentlessCycleCount,  List<DueOccurrence> merged)?  $default,) {final _that = this;
switch (_that) {
case _AlarmStateEntity() when $default != null:
return $default(_that.status,_that.scheduledAt,_that.prayer,_that.strictness,_that.isDryRun,_that.snoozeUsed,_that.remainingEmergencyOverrides,_that.relentlessCycleCount,_that.merged);case _:
  return null;

}
}

}

/// @nodoc


class _AlarmStateEntity implements AlarmStateEntity {
  const _AlarmStateEntity({required this.status, this.scheduledAt, this.prayer = Prayer.fajr, this.strictness = AlarmStrictness.strict, this.isDryRun = false, this.snoozeUsed = false, this.remainingEmergencyOverrides = 3, this.relentlessCycleCount = 0,  List<DueOccurrence> merged = const <DueOccurrence>[]}): _merged = merged;
  

@override final  AlarmStatus status;
@override final  DateTime? scheduledAt;
@override@JsonKey() final  Prayer prayer;
@override@JsonKey() final  AlarmStrictness strictness;
@override@JsonKey() final  bool isDryRun;
@override@JsonKey() final  bool snoozeUsed;
@override@JsonKey() final  int remainingEmergencyOverrides;
@override@JsonKey() final  int relentlessCycleCount;
 final  List<DueOccurrence> _merged;
@override@JsonKey() List<DueOccurrence> get merged {
  if (_merged is EqualUnmodifiableListView) return _merged;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_merged);
}


/// Create a copy of AlarmStateEntity
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AlarmStateEntityCopyWith<_AlarmStateEntity> get copyWith => __$AlarmStateEntityCopyWithImpl<_AlarmStateEntity>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AlarmStateEntity&&(identical(other.status, status) || other.status == status)&&(identical(other.scheduledAt, scheduledAt) || other.scheduledAt == scheduledAt)&&(identical(other.prayer, prayer) || other.prayer == prayer)&&(identical(other.strictness, strictness) || other.strictness == strictness)&&(identical(other.isDryRun, isDryRun) || other.isDryRun == isDryRun)&&(identical(other.snoozeUsed, snoozeUsed) || other.snoozeUsed == snoozeUsed)&&(identical(other.remainingEmergencyOverrides, remainingEmergencyOverrides) || other.remainingEmergencyOverrides == remainingEmergencyOverrides)&&(identical(other.relentlessCycleCount, relentlessCycleCount) || other.relentlessCycleCount == relentlessCycleCount)&&const DeepCollectionEquality().equals(other.merged, _merged));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status,scheduledAt,prayer,strictness,isDryRun,snoozeUsed,remainingEmergencyOverrides,relentlessCycleCount,const DeepCollectionEquality().hash(_merged));
}

@override
String toString() {
    return 'AlarmStateEntity(status: $status, scheduledAt: $scheduledAt, prayer: $prayer, strictness: $strictness, isDryRun: $isDryRun, snoozeUsed: $snoozeUsed, remainingEmergencyOverrides: $remainingEmergencyOverrides, relentlessCycleCount: $relentlessCycleCount, merged: $merged)';
}


}

/// @nodoc
abstract mixin class _$AlarmStateEntityCopyWith<$Res> implements $AlarmStateEntityCopyWith<$Res> {
  factory _$AlarmStateEntityCopyWith(_AlarmStateEntity value, $Res Function(_AlarmStateEntity) _then) = __$AlarmStateEntityCopyWithImpl;
@override @useResult
$Res call({
 AlarmStatus status, DateTime? scheduledAt, Prayer prayer, AlarmStrictness strictness, bool isDryRun, bool snoozeUsed, int remainingEmergencyOverrides, int relentlessCycleCount, List<DueOccurrence> merged
});




}
/// @nodoc
class __$AlarmStateEntityCopyWithImpl<$Res>
    implements _$AlarmStateEntityCopyWith<$Res> {
  __$AlarmStateEntityCopyWithImpl(this._self, this._then);

  final _AlarmStateEntity _self;
  final $Res Function(_AlarmStateEntity) _then;

/// Create a copy of AlarmStateEntity
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? status = null,Object? scheduledAt = freezed,Object? prayer = null,Object? strictness = null,Object? isDryRun = null,Object? snoozeUsed = null,Object? remainingEmergencyOverrides = null,Object? relentlessCycleCount = null,Object? merged = null,}) {
  return _then(_AlarmStateEntity(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as AlarmStatus,scheduledAt: freezed == scheduledAt ? _self.scheduledAt : scheduledAt // ignore: cast_nullable_to_non_nullable
as DateTime?,prayer: null == prayer ? _self.prayer : prayer // ignore: cast_nullable_to_non_nullable
as Prayer,strictness: null == strictness ? _self.strictness : strictness // ignore: cast_nullable_to_non_nullable
as AlarmStrictness,isDryRun: null == isDryRun ? _self.isDryRun : isDryRun // ignore: cast_nullable_to_non_nullable
as bool,snoozeUsed: null == snoozeUsed ? _self.snoozeUsed : snoozeUsed // ignore: cast_nullable_to_non_nullable
as bool,remainingEmergencyOverrides: null == remainingEmergencyOverrides ? _self.remainingEmergencyOverrides : remainingEmergencyOverrides // ignore: cast_nullable_to_non_nullable
as int,relentlessCycleCount: null == relentlessCycleCount ? _self.relentlessCycleCount : relentlessCycleCount // ignore: cast_nullable_to_non_nullable
as int,merged: null == merged ? _self._merged : merged // ignore: cast_nullable_to_non_nullable
as List<DueOccurrence>,
  ));
}


}

// dart format on
