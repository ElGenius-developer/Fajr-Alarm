import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';

/// Bridges the Fajr-only config the v1.0 screens edit and the shared
/// settings plus Fajr alarm that the v1.1 model stores.
extension FajrAlarmConfigMapping on FajrAlarmConfig {
  PrayerCalculationSettings toCalculationSettings() =>
      PrayerCalculationSettings(
        latitude: latitude,
        longitude: longitude,
        cityName: cityName,
        method: calculationMethod,
        madhab: madhab,
      );

  /// The Fajr alarm for this config. Strictness and challenge come from
  /// [previous] so a challenge the user picked survives a v1.0 screen save.
  PrayerAlarm toFajrAlarm({PrayerAlarm? previous}) {
    final PrayerAlarm base = previous ?? PrayerAlarm.defaultFor(Prayer.fajr);
    return base.withEnabled(isEnabled: isEnabled).withLegacyTiming(_timing());
  }

  AlarmTiming _timing() => switch (mode) {
    FajrAlarmMode.manualTime => AlarmTiming.fixed(
      hour: manualHour,
      minute: manualMinute,
    ),
    FajrAlarmMode.relativeToAdhan => AlarmTiming.relative(
      direction: switch (offsetDirection) {
        FajrOffsetDirection.before => AdhanOffsetDirection.before,
        FajrOffsetDirection.at => AdhanOffsetDirection.at,
        FajrOffsetDirection.after => AdhanOffsetDirection.after,
      },
      minutes: offsetDirection == FajrOffsetDirection.at ? 0 : offsetMinutes,
    ),
  };
}

FajrAlarmConfig fajrConfigFrom(
  PrayerCalculationSettings settings,
  PrayerAlarm fajrAlarm,
) {
  final FajrAlarmConfig base = FajrAlarmConfig(
    latitude: settings.latitude,
    longitude: settings.longitude,
    cityName: settings.cityName,
    calculationMethod: settings.method,
    madhab: settings.madhab,
    isEnabled: fajrAlarm.isEnabled,
  );
  return switch (fajrAlarm.timing) {
    FixedTime(:final hour, :final minute) => base.copyWith(
      mode: FajrAlarmMode.manualTime,
      manualHour: hour,
      manualMinute: minute,
    ),
    RelativeToAdhan(:final direction, :final minutes) => base.copyWith(
      mode: FajrAlarmMode.relativeToAdhan,
      offsetDirection: switch (direction) {
        AdhanOffsetDirection.before => FajrOffsetDirection.before,
        AdhanOffsetDirection.at => FajrOffsetDirection.at,
        AdhanOffsetDirection.after => FajrOffsetDirection.after,
      },
      offsetMinutes: minutes,
    ),
  };
}
