// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'prayer_calculation_settings.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PrayerCalculationSettings {

 double get latitude; double get longitude; String? get cityName; FajrCalculationMethod get method; FajrMadhab get madhab;
/// Create a copy of PrayerCalculationSettings
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PrayerCalculationSettingsCopyWith<PrayerCalculationSettings> get copyWith => _$PrayerCalculationSettingsCopyWithImpl<PrayerCalculationSettings>(this as PrayerCalculationSettings, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PrayerCalculationSettings;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PrayerCalculationSettings&&(identical(other.latitude, _this.latitude) || other.latitude == _this.latitude)&&(identical(other.longitude, _this.longitude) || other.longitude == _this.longitude)&&(identical(other.cityName, _this.cityName) || other.cityName == _this.cityName)&&(identical(other.method, _this.method) || other.method == _this.method)&&(identical(other.madhab, _this.madhab) || other.madhab == _this.madhab));
}


@override
int get hashCode {
  final _this = this as PrayerCalculationSettings;
  return Object.hash(runtimeType,_this.latitude,_this.longitude,_this.cityName,_this.method,_this.madhab);
}

@override
String toString() {
  final _this = this as PrayerCalculationSettings;
  return 'PrayerCalculationSettings(latitude: ${_this.latitude}, longitude: ${_this.longitude}, cityName: ${_this.cityName}, method: ${_this.method}, madhab: ${_this.madhab})';
}


}

/// @nodoc
abstract mixin class $PrayerCalculationSettingsCopyWith<$Res>  {
  factory $PrayerCalculationSettingsCopyWith(PrayerCalculationSettings value, $Res Function(PrayerCalculationSettings) _then) = _$PrayerCalculationSettingsCopyWithImpl;
@useResult
$Res call({
 double latitude, double longitude, String? cityName, FajrCalculationMethod method, FajrMadhab madhab
});




}
/// @nodoc
class _$PrayerCalculationSettingsCopyWithImpl<$Res>
    implements $PrayerCalculationSettingsCopyWith<$Res> {
  _$PrayerCalculationSettingsCopyWithImpl(this._self, this._then);

  final PrayerCalculationSettings _self;
  final $Res Function(PrayerCalculationSettings) _then;

/// Create a copy of PrayerCalculationSettings
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? latitude = null,Object? longitude = null,Object? cityName = freezed,Object? method = null,Object? madhab = null,}) {
  return _then(PrayerCalculationSettings(
latitude: null == latitude ? _self.latitude : latitude // ignore: cast_nullable_to_non_nullable
as double,longitude: null == longitude ? _self.longitude : longitude // ignore: cast_nullable_to_non_nullable
as double,cityName: freezed == cityName ? _self.cityName : cityName // ignore: cast_nullable_to_non_nullable
as String?,method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as FajrCalculationMethod,madhab: null == madhab ? _self.madhab : madhab // ignore: cast_nullable_to_non_nullable
as FajrMadhab,
  ));
}

}


/// Adds pattern-matching-related methods to [PrayerCalculationSettings].
extension PrayerCalculationSettingsPatterns on PrayerCalculationSettings {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PrayerCalculationSettings value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PrayerCalculationSettings() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PrayerCalculationSettings value)  $default,){
final _that = this;
switch (_that) {
case _PrayerCalculationSettings():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PrayerCalculationSettings value)?  $default,){
final _that = this;
switch (_that) {
case _PrayerCalculationSettings() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( double latitude,  double longitude,  String? cityName,  FajrCalculationMethod method,  FajrMadhab madhab)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PrayerCalculationSettings() when $default != null:
return $default(_that.latitude,_that.longitude,_that.cityName,_that.method,_that.madhab);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( double latitude,  double longitude,  String? cityName,  FajrCalculationMethod method,  FajrMadhab madhab)  $default,) {final _that = this;
switch (_that) {
case _PrayerCalculationSettings():
return $default(_that.latitude,_that.longitude,_that.cityName,_that.method,_that.madhab);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( double latitude,  double longitude,  String? cityName,  FajrCalculationMethod method,  FajrMadhab madhab)?  $default,) {final _that = this;
switch (_that) {
case _PrayerCalculationSettings() when $default != null:
return $default(_that.latitude,_that.longitude,_that.cityName,_that.method,_that.madhab);case _:
  return null;

}
}

}

/// @nodoc


class _PrayerCalculationSettings implements PrayerCalculationSettings {
  const _PrayerCalculationSettings({required this.latitude, required this.longitude, this.cityName, this.method = FajrCalculationMethod.egyptian, this.madhab = FajrMadhab.shafi});
  

@override final  double latitude;
@override final  double longitude;
@override final  String? cityName;
@override@JsonKey() final  FajrCalculationMethod method;
@override@JsonKey() final  FajrMadhab madhab;

/// Create a copy of PrayerCalculationSettings
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PrayerCalculationSettingsCopyWith<_PrayerCalculationSettings> get copyWith => __$PrayerCalculationSettingsCopyWithImpl<_PrayerCalculationSettings>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PrayerCalculationSettings&&(identical(other.latitude, latitude) || other.latitude == latitude)&&(identical(other.longitude, longitude) || other.longitude == longitude)&&(identical(other.cityName, cityName) || other.cityName == cityName)&&(identical(other.method, method) || other.method == method)&&(identical(other.madhab, madhab) || other.madhab == madhab));
}


@override
int get hashCode {
    return Object.hash(runtimeType,latitude,longitude,cityName,method,madhab);
}

@override
String toString() {
    return 'PrayerCalculationSettings(latitude: $latitude, longitude: $longitude, cityName: $cityName, method: $method, madhab: $madhab)';
}


}

/// @nodoc
abstract mixin class _$PrayerCalculationSettingsCopyWith<$Res> implements $PrayerCalculationSettingsCopyWith<$Res> {
  factory _$PrayerCalculationSettingsCopyWith(_PrayerCalculationSettings value, $Res Function(_PrayerCalculationSettings) _then) = __$PrayerCalculationSettingsCopyWithImpl;
@override @useResult
$Res call({
 double latitude, double longitude, String? cityName, FajrCalculationMethod method, FajrMadhab madhab
});




}
/// @nodoc
class __$PrayerCalculationSettingsCopyWithImpl<$Res>
    implements _$PrayerCalculationSettingsCopyWith<$Res> {
  __$PrayerCalculationSettingsCopyWithImpl(this._self, this._then);

  final _PrayerCalculationSettings _self;
  final $Res Function(_PrayerCalculationSettings) _then;

/// Create a copy of PrayerCalculationSettings
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? latitude = null,Object? longitude = null,Object? cityName = freezed,Object? method = null,Object? madhab = null,}) {
  return _then(_PrayerCalculationSettings(
latitude: null == latitude ? _self.latitude : latitude // ignore: cast_nullable_to_non_nullable
as double,longitude: null == longitude ? _self.longitude : longitude // ignore: cast_nullable_to_non_nullable
as double,cityName: freezed == cityName ? _self.cityName : cityName // ignore: cast_nullable_to_non_nullable
as String?,method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as FajrCalculationMethod,madhab: null == madhab ? _self.madhab : madhab // ignore: cast_nullable_to_non_nullable
as FajrMadhab,
  ));
}


}

// dart format on
