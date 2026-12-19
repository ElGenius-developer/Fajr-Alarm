// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'alarm_timing.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AlarmTiming {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is AlarmTiming);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'AlarmTiming()';
}


}

/// @nodoc
class $AlarmTimingCopyWith<$Res>  {
$AlarmTimingCopyWith(AlarmTiming _, $Res Function(AlarmTiming) __);
}


/// Adds pattern-matching-related methods to [AlarmTiming].
extension AlarmTimingPatterns on AlarmTiming {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( RelativeToAdhan value)?  relative,TResult Function( FixedTime value)?  fixed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case RelativeToAdhan() when relative != null:
return relative(_that);case FixedTime() when fixed != null:
return fixed(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( RelativeToAdhan value)  relative,required TResult Function( FixedTime value)  fixed,}){
final _that = this;
switch (_that) {
case RelativeToAdhan():
return relative(_that);case FixedTime():
return fixed(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( RelativeToAdhan value)?  relative,TResult? Function( FixedTime value)?  fixed,}){
final _that = this;
switch (_that) {
case RelativeToAdhan() when relative != null:
return relative(_that);case FixedTime() when fixed != null:
return fixed(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( AdhanOffsetDirection direction,  int minutes)?  relative,TResult Function( int hour,  int minute)?  fixed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case RelativeToAdhan() when relative != null:
return relative(_that.direction,_that.minutes);case FixedTime() when fixed != null:
return fixed(_that.hour,_that.minute);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( AdhanOffsetDirection direction,  int minutes)  relative,required TResult Function( int hour,  int minute)  fixed,}) {final _that = this;
switch (_that) {
case RelativeToAdhan():
return relative(_that.direction,_that.minutes);case FixedTime():
return fixed(_that.hour,_that.minute);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( AdhanOffsetDirection direction,  int minutes)?  relative,TResult? Function( int hour,  int minute)?  fixed,}) {final _that = this;
switch (_that) {
case RelativeToAdhan() when relative != null:
return relative(_that.direction,_that.minutes);case FixedTime() when fixed != null:
return fixed(_that.hour,_that.minute);case _:
  return null;

}
}

}

/// @nodoc


class RelativeToAdhan extends AlarmTiming {
  const RelativeToAdhan({required this.direction, this.minutes = 0}): super._();
  

 final  AdhanOffsetDirection direction;
@JsonKey() final  int minutes;

/// Create a copy of AlarmTiming
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RelativeToAdhanCopyWith<RelativeToAdhan> get copyWith => _$RelativeToAdhanCopyWithImpl<RelativeToAdhan>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RelativeToAdhan&&(identical(other.direction, direction) || other.direction == direction)&&(identical(other.minutes, minutes) || other.minutes == minutes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,direction,minutes);
}

@override
String toString() {
    return 'AlarmTiming.relative(direction: $direction, minutes: $minutes)';
}


}

/// @nodoc
abstract mixin class $RelativeToAdhanCopyWith<$Res> implements $AlarmTimingCopyWith<$Res> {
  factory $RelativeToAdhanCopyWith(RelativeToAdhan value, $Res Function(RelativeToAdhan) _then) = _$RelativeToAdhanCopyWithImpl;
@useResult
$Res call({
 AdhanOffsetDirection direction, int minutes
});




}
/// @nodoc
class _$RelativeToAdhanCopyWithImpl<$Res>
    implements $RelativeToAdhanCopyWith<$Res> {
  _$RelativeToAdhanCopyWithImpl(this._self, this._then);

  final RelativeToAdhan _self;
  final $Res Function(RelativeToAdhan) _then;

/// Create a copy of AlarmTiming
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? direction = null,Object? minutes = null,}) {
  return _then(RelativeToAdhan(
direction: null == direction ? _self.direction : direction // ignore: cast_nullable_to_non_nullable
as AdhanOffsetDirection,minutes: null == minutes ? _self.minutes : minutes // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class FixedTime extends AlarmTiming {
  const FixedTime({required this.hour, required this.minute}): super._();
  

 final  int hour;
 final  int minute;

/// Create a copy of AlarmTiming
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FixedTimeCopyWith<FixedTime> get copyWith => _$FixedTimeCopyWithImpl<FixedTime>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FixedTime&&(identical(other.hour, hour) || other.hour == hour)&&(identical(other.minute, minute) || other.minute == minute));
}


@override
int get hashCode {
    return Object.hash(runtimeType,hour,minute);
}

@override
String toString() {
    return 'AlarmTiming.fixed(hour: $hour, minute: $minute)';
}


}

/// @nodoc
abstract mixin class $FixedTimeCopyWith<$Res> implements $AlarmTimingCopyWith<$Res> {
  factory $FixedTimeCopyWith(FixedTime value, $Res Function(FixedTime) _then) = _$FixedTimeCopyWithImpl;
@useResult
$Res call({
 int hour, int minute
});




}
/// @nodoc
class _$FixedTimeCopyWithImpl<$Res>
    implements $FixedTimeCopyWith<$Res> {
  _$FixedTimeCopyWithImpl(this._self, this._then);

  final FixedTime _self;
  final $Res Function(FixedTime) _then;

/// Create a copy of AlarmTiming
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? hour = null,Object? minute = null,}) {
  return _then(FixedTime(
hour: null == hour ? _self.hour : hour // ignore: cast_nullable_to_non_nullable
as int,minute: null == minute ? _self.minute : minute // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
