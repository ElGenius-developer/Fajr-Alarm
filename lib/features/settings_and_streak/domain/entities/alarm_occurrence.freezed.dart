// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'alarm_occurrence.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AlarmOccurrence {

 String get prayerId; DateTime get scheduledAt; OccurrenceStatus get status; CompletionMethod? get method;
/// Create a copy of AlarmOccurrence
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AlarmOccurrenceCopyWith<AlarmOccurrence> get copyWith => _$AlarmOccurrenceCopyWithImpl<AlarmOccurrence>(this as AlarmOccurrence, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AlarmOccurrence;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AlarmOccurrence&&(identical(other.prayerId, _this.prayerId) || other.prayerId == _this.prayerId)&&(identical(other.scheduledAt, _this.scheduledAt) || other.scheduledAt == _this.scheduledAt)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.method, _this.method) || other.method == _this.method));
}


@override
int get hashCode {
  final _this = this as AlarmOccurrence;
  return Object.hash(runtimeType,_this.prayerId,_this.scheduledAt,_this.status,_this.method);
}

@override
String toString() {
  final _this = this as AlarmOccurrence;
  return 'AlarmOccurrence(prayerId: ${_this.prayerId}, scheduledAt: ${_this.scheduledAt}, status: ${_this.status}, method: ${_this.method})';
}


}

/// @nodoc
abstract mixin class $AlarmOccurrenceCopyWith<$Res>  {
  factory $AlarmOccurrenceCopyWith(AlarmOccurrence value, $Res Function(AlarmOccurrence) _then) = _$AlarmOccurrenceCopyWithImpl;
@useResult
$Res call({
 String prayerId, DateTime scheduledAt, OccurrenceStatus status, CompletionMethod? method
});




}
/// @nodoc
class _$AlarmOccurrenceCopyWithImpl<$Res>
    implements $AlarmOccurrenceCopyWith<$Res> {
  _$AlarmOccurrenceCopyWithImpl(this._self, this._then);

  final AlarmOccurrence _self;
  final $Res Function(AlarmOccurrence) _then;

/// Create a copy of AlarmOccurrence
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? prayerId = null,Object? scheduledAt = null,Object? status = null,Object? method = freezed,}) {
  return _then(AlarmOccurrence(
prayerId: null == prayerId ? _self.prayerId : prayerId // ignore: cast_nullable_to_non_nullable
as String,scheduledAt: null == scheduledAt ? _self.scheduledAt : scheduledAt // ignore: cast_nullable_to_non_nullable
as DateTime,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as OccurrenceStatus,method: freezed == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as CompletionMethod?,
  ));
}

}


/// Adds pattern-matching-related methods to [AlarmOccurrence].
extension AlarmOccurrencePatterns on AlarmOccurrence {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AlarmOccurrence value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AlarmOccurrence() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AlarmOccurrence value)  $default,){
final _that = this;
switch (_that) {
case _AlarmOccurrence():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AlarmOccurrence value)?  $default,){
final _that = this;
switch (_that) {
case _AlarmOccurrence() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String prayerId,  DateTime scheduledAt,  OccurrenceStatus status,  CompletionMethod? method)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AlarmOccurrence() when $default != null:
return $default(_that.prayerId,_that.scheduledAt,_that.status,_that.method);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String prayerId,  DateTime scheduledAt,  OccurrenceStatus status,  CompletionMethod? method)  $default,) {final _that = this;
switch (_that) {
case _AlarmOccurrence():
return $default(_that.prayerId,_that.scheduledAt,_that.status,_that.method);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String prayerId,  DateTime scheduledAt,  OccurrenceStatus status,  CompletionMethod? method)?  $default,) {final _that = this;
switch (_that) {
case _AlarmOccurrence() when $default != null:
return $default(_that.prayerId,_that.scheduledAt,_that.status,_that.method);case _:
  return null;

}
}

}

/// @nodoc


class _AlarmOccurrence extends AlarmOccurrence {
  const _AlarmOccurrence({required this.prayerId, required this.scheduledAt, this.status = OccurrenceStatus.pending, this.method}): super._();
  

@override final  String prayerId;
@override final  DateTime scheduledAt;
@override@JsonKey() final  OccurrenceStatus status;
@override final  CompletionMethod? method;

/// Create a copy of AlarmOccurrence
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AlarmOccurrenceCopyWith<_AlarmOccurrence> get copyWith => __$AlarmOccurrenceCopyWithImpl<_AlarmOccurrence>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AlarmOccurrence&&(identical(other.prayerId, prayerId) || other.prayerId == prayerId)&&(identical(other.scheduledAt, scheduledAt) || other.scheduledAt == scheduledAt)&&(identical(other.status, status) || other.status == status)&&(identical(other.method, method) || other.method == method));
}


@override
int get hashCode {
    return Object.hash(runtimeType,prayerId,scheduledAt,status,method);
}

@override
String toString() {
    return 'AlarmOccurrence(prayerId: $prayerId, scheduledAt: $scheduledAt, status: $status, method: $method)';
}


}

/// @nodoc
abstract mixin class _$AlarmOccurrenceCopyWith<$Res> implements $AlarmOccurrenceCopyWith<$Res> {
  factory _$AlarmOccurrenceCopyWith(_AlarmOccurrence value, $Res Function(_AlarmOccurrence) _then) = __$AlarmOccurrenceCopyWithImpl;
@override @useResult
$Res call({
 String prayerId, DateTime scheduledAt, OccurrenceStatus status, CompletionMethod? method
});




}
/// @nodoc
class __$AlarmOccurrenceCopyWithImpl<$Res>
    implements _$AlarmOccurrenceCopyWith<$Res> {
  __$AlarmOccurrenceCopyWithImpl(this._self, this._then);

  final _AlarmOccurrence _self;
  final $Res Function(_AlarmOccurrence) _then;

/// Create a copy of AlarmOccurrence
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? prayerId = null,Object? scheduledAt = null,Object? status = null,Object? method = freezed,}) {
  return _then(_AlarmOccurrence(
prayerId: null == prayerId ? _self.prayerId : prayerId // ignore: cast_nullable_to_non_nullable
as String,scheduledAt: null == scheduledAt ? _self.scheduledAt : scheduledAt // ignore: cast_nullable_to_non_nullable
as DateTime,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as OccurrenceStatus,method: freezed == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as CompletionMethod?,
  ));
}


}

// dart format on
