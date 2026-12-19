import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'prayer_schedule.freezed.dart';

/// One calendar day of calculated adhan times: the five prayers and sunrise.
/// Jumuah is never stored; it is the Dhuhr adhan on a Friday.
@freezed
sealed class PrayerSchedule with _$PrayerSchedule {
  const PrayerSchedule._();

  const factory PrayerSchedule({
    required DateTime date,
    required DateTime fajrTime,
    required DateTime sunriseTime,
    required DateTime dhuhrTime,
    required DateTime asrTime,
    required DateTime maghribTime,
    required DateTime ishaTime,
  }) = _PrayerSchedule;

  bool get isFriday => date.weekday == DateTime.friday;

  /// Adhan time of [prayer] on this day, or null for Jumuah on a non-Friday.
  DateTime? adhanOf(Prayer prayer) => switch (prayer) {
    Prayer.fajr => fajrTime,
    Prayer.dhuhr => dhuhrTime,
    Prayer.asr => asrTime,
    Prayer.maghrib => maghribTime,
    Prayer.isha => ishaTime,
    Prayer.jumuah => isFriday ? dhuhrTime : null,
  };
}
