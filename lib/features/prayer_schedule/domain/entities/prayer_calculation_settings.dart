import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'prayer_calculation_settings.freezed.dart';

/// Location and calculation rules shared by all six prayer alarms.
@freezed
sealed class PrayerCalculationSettings with _$PrayerCalculationSettings {
  const factory PrayerCalculationSettings({
    required double latitude,
    required double longitude,
    String? cityName,
    @Default(FajrCalculationMethod.egyptian) FajrCalculationMethod method,
    @Default(FajrMadhab.shafi) FajrMadhab madhab,
  }) = _PrayerCalculationSettings;

  /// Cairo, used until the user picks a location.
  static const PrayerCalculationSettings cairo = PrayerCalculationSettings(
    latitude: 30.0444,
    longitude: 31.2357,
    cityName: 'Cairo',
  );
}
