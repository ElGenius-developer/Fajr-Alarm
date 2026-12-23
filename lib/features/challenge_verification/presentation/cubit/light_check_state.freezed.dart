// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'light_check_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LightCheckState {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LightCheckState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'LightCheckState()';
}


}

/// @nodoc
class $LightCheckStateCopyWith<$Res>  {
$LightCheckStateCopyWith(LightCheckState _, $Res Function(LightCheckState) __);
}


/// Adds pattern-matching-related methods to [LightCheckState].
extension LightCheckStatePatterns on LightCheckState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( LightCheckInitial value)?  initial,TResult Function( LightCheckMeasuring value)?  measuring,TResult Function( LightCheckPassed value)?  passed,TResult Function( LightCheckFailed value)?  failed,TResult Function( LightCheckUnavailable value)?  unavailable,required TResult orElse(),}){
final _that = this;
switch (_that) {
case LightCheckInitial() when initial != null:
return initial(_that);case LightCheckMeasuring() when measuring != null:
return measuring(_that);case LightCheckPassed() when passed != null:
return passed(_that);case LightCheckFailed() when failed != null:
return failed(_that);case LightCheckUnavailable() when unavailable != null:
return unavailable(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( LightCheckInitial value)  initial,required TResult Function( LightCheckMeasuring value)  measuring,required TResult Function( LightCheckPassed value)  passed,required TResult Function( LightCheckFailed value)  failed,required TResult Function( LightCheckUnavailable value)  unavailable,}){
final _that = this;
switch (_that) {
case LightCheckInitial():
return initial(_that);case LightCheckMeasuring():
return measuring(_that);case LightCheckPassed():
return passed(_that);case LightCheckFailed():
return failed(_that);case LightCheckUnavailable():
return unavailable(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( LightCheckInitial value)?  initial,TResult? Function( LightCheckMeasuring value)?  measuring,TResult? Function( LightCheckPassed value)?  passed,TResult? Function( LightCheckFailed value)?  failed,TResult? Function( LightCheckUnavailable value)?  unavailable,}){
final _that = this;
switch (_that) {
case LightCheckInitial() when initial != null:
return initial(_that);case LightCheckMeasuring() when measuring != null:
return measuring(_that);case LightCheckPassed() when passed != null:
return passed(_that);case LightCheckFailed() when failed != null:
return failed(_that);case LightCheckUnavailable() when unavailable != null:
return unavailable(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  initial,TResult Function( int failedCount)?  measuring,TResult Function( LightMeasurement measurement)?  passed,TResult Function( int count,  LightMeasurement measurement,  bool isRinging)?  failed,TResult Function( Failure failure,  int failedCount,  bool isRinging)?  unavailable,required TResult orElse(),}) {final _that = this;
switch (_that) {
case LightCheckInitial() when initial != null:
return initial();case LightCheckMeasuring() when measuring != null:
return measuring(_that.failedCount);case LightCheckPassed() when passed != null:
return passed(_that.measurement);case LightCheckFailed() when failed != null:
return failed(_that.count,_that.measurement,_that.isRinging);case LightCheckUnavailable() when unavailable != null:
return unavailable(_that.failure,_that.failedCount,_that.isRinging);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  initial,required TResult Function( int failedCount)  measuring,required TResult Function( LightMeasurement measurement)  passed,required TResult Function( int count,  LightMeasurement measurement,  bool isRinging)  failed,required TResult Function( Failure failure,  int failedCount,  bool isRinging)  unavailable,}) {final _that = this;
switch (_that) {
case LightCheckInitial():
return initial();case LightCheckMeasuring():
return measuring(_that.failedCount);case LightCheckPassed():
return passed(_that.measurement);case LightCheckFailed():
return failed(_that.count,_that.measurement,_that.isRinging);case LightCheckUnavailable():
return unavailable(_that.failure,_that.failedCount,_that.isRinging);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  initial,TResult? Function( int failedCount)?  measuring,TResult? Function( LightMeasurement measurement)?  passed,TResult? Function( int count,  LightMeasurement measurement,  bool isRinging)?  failed,TResult? Function( Failure failure,  int failedCount,  bool isRinging)?  unavailable,}) {final _that = this;
switch (_that) {
case LightCheckInitial() when initial != null:
return initial();case LightCheckMeasuring() when measuring != null:
return measuring(_that.failedCount);case LightCheckPassed() when passed != null:
return passed(_that.measurement);case LightCheckFailed() when failed != null:
return failed(_that.count,_that.measurement,_that.isRinging);case LightCheckUnavailable() when unavailable != null:
return unavailable(_that.failure,_that.failedCount,_that.isRinging);case _:
  return null;

}
}

}

/// @nodoc


class LightCheckInitial extends LightCheckState {
  const LightCheckInitial(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LightCheckInitial);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'LightCheckState.initial()';
}


}




/// @nodoc


class LightCheckMeasuring extends LightCheckState {
  const LightCheckMeasuring({this.failedCount = 0}): super._();
  

@JsonKey() final  int failedCount;

/// Create a copy of LightCheckState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LightCheckMeasuringCopyWith<LightCheckMeasuring> get copyWith => _$LightCheckMeasuringCopyWithImpl<LightCheckMeasuring>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LightCheckMeasuring&&(identical(other.failedCount, failedCount) || other.failedCount == failedCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,failedCount);
}

@override
String toString() {
    return 'LightCheckState.measuring(failedCount: $failedCount)';
}


}

/// @nodoc
abstract mixin class $LightCheckMeasuringCopyWith<$Res> implements $LightCheckStateCopyWith<$Res> {
  factory $LightCheckMeasuringCopyWith(LightCheckMeasuring value, $Res Function(LightCheckMeasuring) _then) = _$LightCheckMeasuringCopyWithImpl;
@useResult
$Res call({
 int failedCount
});




}
/// @nodoc
class _$LightCheckMeasuringCopyWithImpl<$Res>
    implements $LightCheckMeasuringCopyWith<$Res> {
  _$LightCheckMeasuringCopyWithImpl(this._self, this._then);

  final LightCheckMeasuring _self;
  final $Res Function(LightCheckMeasuring) _then;

/// Create a copy of LightCheckState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? failedCount = null,}) {
  return _then(LightCheckMeasuring(
failedCount: null == failedCount ? _self.failedCount : failedCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class LightCheckPassed extends LightCheckState {
  const LightCheckPassed(this.measurement): super._();
  

 final  LightMeasurement measurement;

/// Create a copy of LightCheckState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LightCheckPassedCopyWith<LightCheckPassed> get copyWith => _$LightCheckPassedCopyWithImpl<LightCheckPassed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LightCheckPassed&&(identical(other.measurement, measurement) || other.measurement == measurement));
}


@override
int get hashCode {
    return Object.hash(runtimeType,measurement);
}

@override
String toString() {
    return 'LightCheckState.passed(measurement: $measurement)';
}


}

/// @nodoc
abstract mixin class $LightCheckPassedCopyWith<$Res> implements $LightCheckStateCopyWith<$Res> {
  factory $LightCheckPassedCopyWith(LightCheckPassed value, $Res Function(LightCheckPassed) _then) = _$LightCheckPassedCopyWithImpl;
@useResult
$Res call({
 LightMeasurement measurement
});


$LightMeasurementCopyWith<$Res> get measurement;

}
/// @nodoc
class _$LightCheckPassedCopyWithImpl<$Res>
    implements $LightCheckPassedCopyWith<$Res> {
  _$LightCheckPassedCopyWithImpl(this._self, this._then);

  final LightCheckPassed _self;
  final $Res Function(LightCheckPassed) _then;

/// Create a copy of LightCheckState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? measurement = null,}) {
  return _then(LightCheckPassed(
null == measurement ? _self.measurement : measurement // ignore: cast_nullable_to_non_nullable
as LightMeasurement,
  ));
}

/// Create a copy of LightCheckState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LightMeasurementCopyWith<$Res> get measurement {
  
  return $LightMeasurementCopyWith<$Res>(_self.measurement, (value) {
    return _then(_self.copyWith(measurement: value));
  });
}
}

/// @nodoc


class LightCheckFailed extends LightCheckState {
  const LightCheckFailed({required this.count, required this.measurement, this.isRinging = false}): super._();
  

 final  int count;
 final  LightMeasurement measurement;
@JsonKey() final  bool isRinging;

/// Create a copy of LightCheckState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LightCheckFailedCopyWith<LightCheckFailed> get copyWith => _$LightCheckFailedCopyWithImpl<LightCheckFailed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LightCheckFailed&&(identical(other.count, count) || other.count == count)&&(identical(other.measurement, measurement) || other.measurement == measurement)&&(identical(other.isRinging, isRinging) || other.isRinging == isRinging));
}


@override
int get hashCode {
    return Object.hash(runtimeType,count,measurement,isRinging);
}

@override
String toString() {
    return 'LightCheckState.failed(count: $count, measurement: $measurement, isRinging: $isRinging)';
}


}

/// @nodoc
abstract mixin class $LightCheckFailedCopyWith<$Res> implements $LightCheckStateCopyWith<$Res> {
  factory $LightCheckFailedCopyWith(LightCheckFailed value, $Res Function(LightCheckFailed) _then) = _$LightCheckFailedCopyWithImpl;
@useResult
$Res call({
 int count, LightMeasurement measurement, bool isRinging
});


$LightMeasurementCopyWith<$Res> get measurement;

}
/// @nodoc
class _$LightCheckFailedCopyWithImpl<$Res>
    implements $LightCheckFailedCopyWith<$Res> {
  _$LightCheckFailedCopyWithImpl(this._self, this._then);

  final LightCheckFailed _self;
  final $Res Function(LightCheckFailed) _then;

/// Create a copy of LightCheckState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? count = null,Object? measurement = null,Object? isRinging = null,}) {
  return _then(LightCheckFailed(
count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,measurement: null == measurement ? _self.measurement : measurement // ignore: cast_nullable_to_non_nullable
as LightMeasurement,isRinging: null == isRinging ? _self.isRinging : isRinging // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of LightCheckState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LightMeasurementCopyWith<$Res> get measurement {
  
  return $LightMeasurementCopyWith<$Res>(_self.measurement, (value) {
    return _then(_self.copyWith(measurement: value));
  });
}
}

/// @nodoc


class LightCheckUnavailable extends LightCheckState {
  const LightCheckUnavailable({required this.failure, this.failedCount = 0, this.isRinging = false}): super._();
  

 final  Failure failure;
@JsonKey() final  int failedCount;
@JsonKey() final  bool isRinging;

/// Create a copy of LightCheckState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LightCheckUnavailableCopyWith<LightCheckUnavailable> get copyWith => _$LightCheckUnavailableCopyWithImpl<LightCheckUnavailable>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LightCheckUnavailable&&(identical(other.failure, failure) || other.failure == failure)&&(identical(other.failedCount, failedCount) || other.failedCount == failedCount)&&(identical(other.isRinging, isRinging) || other.isRinging == isRinging));
}


@override
int get hashCode {
    return Object.hash(runtimeType,failure,failedCount,isRinging);
}

@override
String toString() {
    return 'LightCheckState.unavailable(failure: $failure, failedCount: $failedCount, isRinging: $isRinging)';
}


}

/// @nodoc
abstract mixin class $LightCheckUnavailableCopyWith<$Res> implements $LightCheckStateCopyWith<$Res> {
  factory $LightCheckUnavailableCopyWith(LightCheckUnavailable value, $Res Function(LightCheckUnavailable) _then) = _$LightCheckUnavailableCopyWithImpl;
@useResult
$Res call({
 Failure failure, int failedCount, bool isRinging
});


$FailureCopyWith<$Res> get failure;

}
/// @nodoc
class _$LightCheckUnavailableCopyWithImpl<$Res>
    implements $LightCheckUnavailableCopyWith<$Res> {
  _$LightCheckUnavailableCopyWithImpl(this._self, this._then);

  final LightCheckUnavailable _self;
  final $Res Function(LightCheckUnavailable) _then;

/// Create a copy of LightCheckState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? failure = null,Object? failedCount = null,Object? isRinging = null,}) {
  return _then(LightCheckUnavailable(
failure: null == failure ? _self.failure : failure // ignore: cast_nullable_to_non_nullable
as Failure,failedCount: null == failedCount ? _self.failedCount : failedCount // ignore: cast_nullable_to_non_nullable
as int,isRinging: null == isRinging ? _self.isRinging : isRinging // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of LightCheckState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FailureCopyWith<$Res> get failure {
  
  return $FailureCopyWith<$Res>(_self.failure, (value) {
    return _then(_self.copyWith(failure: value));
  });
}
}

// dart format on
