// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'light_measurement.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LightMeasurement {

 double get medianLuma;/// Share (0-1) of frame cells that are lit.
 double get litCellShare; bool get passed;
/// Create a copy of LightMeasurement
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LightMeasurementCopyWith<LightMeasurement> get copyWith => _$LightMeasurementCopyWithImpl<LightMeasurement>(this as LightMeasurement, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LightMeasurement;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LightMeasurement&&(identical(other.medianLuma, _this.medianLuma) || other.medianLuma == _this.medianLuma)&&(identical(other.litCellShare, _this.litCellShare) || other.litCellShare == _this.litCellShare)&&(identical(other.passed, _this.passed) || other.passed == _this.passed));
}


@override
int get hashCode {
  final _this = this as LightMeasurement;
  return Object.hash(runtimeType,_this.medianLuma,_this.litCellShare,_this.passed);
}

@override
String toString() {
  final _this = this as LightMeasurement;
  return 'LightMeasurement(medianLuma: ${_this.medianLuma}, litCellShare: ${_this.litCellShare}, passed: ${_this.passed})';
}


}

/// @nodoc
abstract mixin class $LightMeasurementCopyWith<$Res>  {
  factory $LightMeasurementCopyWith(LightMeasurement value, $Res Function(LightMeasurement) _then) = _$LightMeasurementCopyWithImpl;
@useResult
$Res call({
 double medianLuma, double litCellShare, bool passed
});




}
/// @nodoc
class _$LightMeasurementCopyWithImpl<$Res>
    implements $LightMeasurementCopyWith<$Res> {
  _$LightMeasurementCopyWithImpl(this._self, this._then);

  final LightMeasurement _self;
  final $Res Function(LightMeasurement) _then;

/// Create a copy of LightMeasurement
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? medianLuma = null,Object? litCellShare = null,Object? passed = null,}) {
  return _then(LightMeasurement(
medianLuma: null == medianLuma ? _self.medianLuma : medianLuma // ignore: cast_nullable_to_non_nullable
as double,litCellShare: null == litCellShare ? _self.litCellShare : litCellShare // ignore: cast_nullable_to_non_nullable
as double,passed: null == passed ? _self.passed : passed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [LightMeasurement].
extension LightMeasurementPatterns on LightMeasurement {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LightMeasurement value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LightMeasurement() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LightMeasurement value)  $default,){
final _that = this;
switch (_that) {
case _LightMeasurement():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LightMeasurement value)?  $default,){
final _that = this;
switch (_that) {
case _LightMeasurement() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( double medianLuma,  double litCellShare,  bool passed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LightMeasurement() when $default != null:
return $default(_that.medianLuma,_that.litCellShare,_that.passed);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( double medianLuma,  double litCellShare,  bool passed)  $default,) {final _that = this;
switch (_that) {
case _LightMeasurement():
return $default(_that.medianLuma,_that.litCellShare,_that.passed);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( double medianLuma,  double litCellShare,  bool passed)?  $default,) {final _that = this;
switch (_that) {
case _LightMeasurement() when $default != null:
return $default(_that.medianLuma,_that.litCellShare,_that.passed);case _:
  return null;

}
}

}

/// @nodoc


class _LightMeasurement implements LightMeasurement {
  const _LightMeasurement({required this.medianLuma, required this.litCellShare, required this.passed});
  

@override final  double medianLuma;
/// Share (0-1) of frame cells that are lit.
@override final  double litCellShare;
@override final  bool passed;

/// Create a copy of LightMeasurement
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LightMeasurementCopyWith<_LightMeasurement> get copyWith => __$LightMeasurementCopyWithImpl<_LightMeasurement>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LightMeasurement&&(identical(other.medianLuma, medianLuma) || other.medianLuma == medianLuma)&&(identical(other.litCellShare, litCellShare) || other.litCellShare == litCellShare)&&(identical(other.passed, passed) || other.passed == passed));
}


@override
int get hashCode {
    return Object.hash(runtimeType,medianLuma,litCellShare,passed);
}

@override
String toString() {
    return 'LightMeasurement(medianLuma: $medianLuma, litCellShare: $litCellShare, passed: $passed)';
}


}

/// @nodoc
abstract mixin class _$LightMeasurementCopyWith<$Res> implements $LightMeasurementCopyWith<$Res> {
  factory _$LightMeasurementCopyWith(_LightMeasurement value, $Res Function(_LightMeasurement) _then) = __$LightMeasurementCopyWithImpl;
@override @useResult
$Res call({
 double medianLuma, double litCellShare, bool passed
});




}
/// @nodoc
class __$LightMeasurementCopyWithImpl<$Res>
    implements _$LightMeasurementCopyWith<$Res> {
  __$LightMeasurementCopyWithImpl(this._self, this._then);

  final _LightMeasurement _self;
  final $Res Function(_LightMeasurement) _then;

/// Create a copy of LightMeasurement
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? medianLuma = null,Object? litCellShare = null,Object? passed = null,}) {
  return _then(_LightMeasurement(
medianLuma: null == medianLuma ? _self.medianLuma : medianLuma // ignore: cast_nullable_to_non_nullable
as double,litCellShare: null == litCellShare ? _self.litCellShare : litCellShare // ignore: cast_nullable_to_non_nullable
as double,passed: null == passed ? _self.passed : passed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
