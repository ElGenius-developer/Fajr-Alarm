// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'prayer_schedule.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PrayerSchedule {

 DateTime get date; DateTime get fajrTime; DateTime get sunriseTime; DateTime get dhuhrTime; DateTime get asrTime; DateTime get maghribTime; DateTime get ishaTime;
/// Create a copy of PrayerSchedule
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PrayerScheduleCopyWith<PrayerSchedule> get copyWith => _$PrayerScheduleCopyWithImpl<PrayerSchedule>(this as PrayerSchedule, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PrayerSchedule;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PrayerSchedule&&(identical(other.date, _this.date) || other.date == _this.date)&&(identical(other.fajrTime, _this.fajrTime) || other.fajrTime == _this.fajrTime)&&(identical(other.sunriseTime, _this.sunriseTime) || other.sunriseTime == _this.sunriseTime)&&(identical(other.dhuhrTime, _this.dhuhrTime) || other.dhuhrTime == _this.dhuhrTime)&&(identical(other.asrTime, _this.asrTime) || other.asrTime == _this.asrTime)&&(identical(other.maghribTime, _this.maghribTime) || other.maghribTime == _this.maghribTime)&&(identical(other.ishaTime, _this.ishaTime) || other.ishaTime == _this.ishaTime));
}


@override
int get hashCode {
  final _this = this as PrayerSchedule;
  return Object.hash(runtimeType,_this.date,_this.fajrTime,_this.sunriseTime,_this.dhuhrTime,_this.asrTime,_this.maghribTime,_this.ishaTime);
}

@override
String toString() {
  final _this = this as PrayerSchedule;
  return 'PrayerSchedule(date: ${_this.date}, fajrTime: ${_this.fajrTime}, sunriseTime: ${_this.sunriseTime}, dhuhrTime: ${_this.dhuhrTime}, asrTime: ${_this.asrTime}, maghribTime: ${_this.maghribTime}, ishaTime: ${_this.ishaTime})';
}


}

/// @nodoc
abstract mixin class $PrayerScheduleCopyWith<$Res>  {
  factory $PrayerScheduleCopyWith(PrayerSchedule value, $Res Function(PrayerSchedule) _then) = _$PrayerScheduleCopyWithImpl;
@useResult
$Res call({
 DateTime date, DateTime fajrTime, DateTime sunriseTime, DateTime dhuhrTime, DateTime asrTime, DateTime maghribTime, DateTime ishaTime
});




}
/// @nodoc
class _$PrayerScheduleCopyWithImpl<$Res>
    implements $PrayerScheduleCopyWith<$Res> {
  _$PrayerScheduleCopyWithImpl(this._self, this._then);

  final PrayerSchedule _self;
  final $Res Function(PrayerSchedule) _then;

/// Create a copy of PrayerSchedule
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? date = null,Object? fajrTime = null,Object? sunriseTime = null,Object? dhuhrTime = null,Object? asrTime = null,Object? maghribTime = null,Object? ishaTime = null,}) {
  return _then(PrayerSchedule(
date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as DateTime,fajrTime: null == fajrTime ? _self.fajrTime : fajrTime // ignore: cast_nullable_to_non_nullable
as DateTime,sunriseTime: null == sunriseTime ? _self.sunriseTime : sunriseTime // ignore: cast_nullable_to_non_nullable
as DateTime,dhuhrTime: null == dhuhrTime ? _self.dhuhrTime : dhuhrTime // ignore: cast_nullable_to_non_nullable
as DateTime,asrTime: null == asrTime ? _self.asrTime : asrTime // ignore: cast_nullable_to_non_nullable
as DateTime,maghribTime: null == maghribTime ? _self.maghribTime : maghribTime // ignore: cast_nullable_to_non_nullable
as DateTime,ishaTime: null == ishaTime ? _self.ishaTime : ishaTime // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [PrayerSchedule].
extension PrayerSchedulePatterns on PrayerSchedule {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PrayerSchedule value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PrayerSchedule() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PrayerSchedule value)  $default,){
final _that = this;
switch (_that) {
case _PrayerSchedule():
return $default(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PrayerSchedule value)?  $default,){
final _that = this;
switch (_that) {
case _PrayerSchedule() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DateTime date,  DateTime fajrTime,  DateTime sunriseTime,  DateTime dhuhrTime,  DateTime asrTime,  DateTime maghribTime,  DateTime ishaTime)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PrayerSchedule() when $default != null:
return $default(_that.date,_that.fajrTime,_that.sunriseTime,_that.dhuhrTime,_that.asrTime,_that.maghribTime,_that.ishaTime);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DateTime date,  DateTime fajrTime,  DateTime sunriseTime,  DateTime dhuhrTime,  DateTime asrTime,  DateTime maghribTime,  DateTime ishaTime)  $default,) {final _that = this;
switch (_that) {
case _PrayerSchedule():
return $default(_that.date,_that.fajrTime,_that.sunriseTime,_that.dhuhrTime,_that.asrTime,_that.maghribTime,_that.ishaTime);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DateTime date,  DateTime fajrTime,  DateTime sunriseTime,  DateTime dhuhrTime,  DateTime asrTime,  DateTime maghribTime,  DateTime ishaTime)?  $default,) {final _that = this;
switch (_that) {
case _PrayerSchedule() when $default != null:
return $default(_that.date,_that.fajrTime,_that.sunriseTime,_that.dhuhrTime,_that.asrTime,_that.maghribTime,_that.ishaTime);case _:
  return null;

}
}

}

/// @nodoc


class _PrayerSchedule extends PrayerSchedule {
  const _PrayerSchedule({required this.date, required this.fajrTime, required this.sunriseTime, required this.dhuhrTime, required this.asrTime, required this.maghribTime, required this.ishaTime}): super._();
  

@override final  DateTime date;
@override final  DateTime fajrTime;
@override final  DateTime sunriseTime;
@override final  DateTime dhuhrTime;
@override final  DateTime asrTime;
@override final  DateTime maghribTime;
@override final  DateTime ishaTime;

/// Create a copy of PrayerSchedule
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PrayerScheduleCopyWith<_PrayerSchedule> get copyWith => __$PrayerScheduleCopyWithImpl<_PrayerSchedule>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PrayerSchedule&&(identical(other.date, date) || other.date == date)&&(identical(other.fajrTime, fajrTime) || other.fajrTime == fajrTime)&&(identical(other.sunriseTime, sunriseTime) || other.sunriseTime == sunriseTime)&&(identical(other.dhuhrTime, dhuhrTime) || other.dhuhrTime == dhuhrTime)&&(identical(other.asrTime, asrTime) || other.asrTime == asrTime)&&(identical(other.maghribTime, maghribTime) || other.maghribTime == maghribTime)&&(identical(other.ishaTime, ishaTime) || other.ishaTime == ishaTime));
}


@override
int get hashCode {
    return Object.hash(runtimeType,date,fajrTime,sunriseTime,dhuhrTime,asrTime,maghribTime,ishaTime);
}

@override
String toString() {
    return 'PrayerSchedule(date: $date, fajrTime: $fajrTime, sunriseTime: $sunriseTime, dhuhrTime: $dhuhrTime, asrTime: $asrTime, maghribTime: $maghribTime, ishaTime: $ishaTime)';
}


}

/// @nodoc
abstract mixin class _$PrayerScheduleCopyWith<$Res> implements $PrayerScheduleCopyWith<$Res> {
  factory _$PrayerScheduleCopyWith(_PrayerSchedule value, $Res Function(_PrayerSchedule) _then) = __$PrayerScheduleCopyWithImpl;
@override @useResult
$Res call({
 DateTime date, DateTime fajrTime, DateTime sunriseTime, DateTime dhuhrTime, DateTime asrTime, DateTime maghribTime, DateTime ishaTime
});




}
/// @nodoc
class __$PrayerScheduleCopyWithImpl<$Res>
    implements _$PrayerScheduleCopyWith<$Res> {
  __$PrayerScheduleCopyWithImpl(this._self, this._then);

  final _PrayerSchedule _self;
  final $Res Function(_PrayerSchedule) _then;

/// Create a copy of PrayerSchedule
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? date = null,Object? fajrTime = null,Object? sunriseTime = null,Object? dhuhrTime = null,Object? asrTime = null,Object? maghribTime = null,Object? ishaTime = null,}) {
  return _then(_PrayerSchedule(
date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as DateTime,fajrTime: null == fajrTime ? _self.fajrTime : fajrTime // ignore: cast_nullable_to_non_nullable
as DateTime,sunriseTime: null == sunriseTime ? _self.sunriseTime : sunriseTime // ignore: cast_nullable_to_non_nullable
as DateTime,dhuhrTime: null == dhuhrTime ? _self.dhuhrTime : dhuhrTime // ignore: cast_nullable_to_non_nullable
as DateTime,asrTime: null == asrTime ? _self.asrTime : asrTime // ignore: cast_nullable_to_non_nullable
as DateTime,maghribTime: null == maghribTime ? _self.maghribTime : maghribTime // ignore: cast_nullable_to_non_nullable
as DateTime,ishaTime: null == ishaTime ? _self.ishaTime : ishaTime // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
