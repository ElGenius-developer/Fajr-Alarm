import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';

/// The span from a prayer's adhan until its time ends (Prayer Window).
/// Fajr ends at sunrise, Jumuah at Asr, Isha at the next day's Fajr, and every
/// other prayer at the next adhan.
class PrayerWindow {
  const PrayerWindow({required this.start, required this.end});

  /// Window of [prayer] on [day]. [nextDay] supplies the Fajr that ends Isha;
  /// without it the same Fajr time a day later is used.
  factory PrayerWindow.of(
    Prayer prayer,
    PrayerSchedule day, {
    PrayerSchedule? nextDay,
  }) {
    return switch (prayer) {
      Prayer.fajr => PrayerWindow(start: day.fajrTime, end: day.sunriseTime),
      Prayer.dhuhr ||
      Prayer.jumuah => PrayerWindow(start: day.dhuhrTime, end: day.asrTime),
      Prayer.asr => PrayerWindow(start: day.asrTime, end: day.maghribTime),
      Prayer.maghrib => PrayerWindow(start: day.maghribTime, end: day.ishaTime),
      Prayer.isha => PrayerWindow(
        start: day.ishaTime,
        end: nextDay?.fajrTime ?? day.fajrTime.add(const Duration(days: 1)),
      ),
    };
  }

  final DateTime start;
  final DateTime end;
}
