import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';

/// Predictable adhan times: Fajr 04:00, sunrise 05:30, Dhuhr 12:00,
/// Asr 15:30, Maghrib 18:00, Isha 19:30.
PrayerSchedule fixedDay(DateTime date) {
  DateTime at(int h, [int m = 0]) =>
      DateTime(date.year, date.month, date.day, h, m);
  return PrayerSchedule(
    date: DateTime(date.year, date.month, date.day),
    fajrTime: at(4),
    sunriseTime: at(5, 30),
    dhuhrTime: at(12),
    asrTime: at(15, 30),
    maghribTime: at(18),
    ishaTime: at(19, 30),
  );
}

List<PrayerSchedule> fixedDays(DateTime from, [int count = 16]) =>
    <PrayerSchedule>[
      for (int i = -1; i < count; i++)
        fixedDay(DateTime(from.year, from.month, from.day + i)),
    ];
