import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fixed_time_warning.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

// Friday 2026-05-01 and Saturday 2026-05-02 with Cairo-like times.
PrayerSchedule day(DateTime date, {int fajrMinute = 15}) => PrayerSchedule(
  date: date,
  fajrTime: DateTime(date.year, date.month, date.day, 4, fajrMinute),
  sunriseTime: DateTime(date.year, date.month, date.day, 5, 45),
  dhuhrTime: DateTime(date.year, date.month, date.day, 12),
  asrTime: DateTime(date.year, date.month, date.day, 15, 30),
  maghribTime: DateTime(date.year, date.month, date.day, 18, 40),
  ishaTime: DateTime(date.year, date.month, date.day, 20, 5),
);

void main() {
  const rule = FixedTimeWarningRule();
  final today = day(DateTime(2026, 5, 1));
  final tomorrow = day(DateTime(2026, 5, 2), fajrMinute: 14);

  FixedTimeWarning? check(
    Prayer prayer,
    int hour,
    int minute, {
    bool withNextDay = true,
  }) => rule.evaluate(
    prayer: prayer,
    time: FixedTime(hour: hour, minute: minute),
    day: today,
    nextDay: withNextDay ? tomorrow : null,
  );

  group('before the adhan', () {
    test('exactly one hour before the adhan is accepted', () {
      expect(check(Prayer.dhuhr, 11, 0), isNull);
    });

    test('one minute over an hour before the adhan warns', () {
      expect(
        check(Prayer.dhuhr, 10, 59),
        FixedTimeWarning.moreThanOneHourBeforeAdhan,
      );
    });

    test('Fajr set at 02:00 warns that it is far before the adhan', () {
      expect(
        check(Prayer.fajr, 2, 0),
        FixedTimeWarning.moreThanOneHourBeforeAdhan,
      );
    });
  });

  group('inside and after the window', () {
    test('the adhan minute itself is accepted', () {
      expect(check(Prayer.asr, 15, 30), isNull);
    });

    test('Fajr is fine until sunrise and warns from sunrise on', () {
      expect(check(Prayer.fajr, 5, 44), isNull);
      expect(check(Prayer.fajr, 5, 45), FixedTimeWarning.afterPrayerWindow);
      expect(check(Prayer.fajr, 6, 30), FixedTimeWarning.afterPrayerWindow);
    });

    test('Dhuhr ends at Asr', () {
      expect(check(Prayer.dhuhr, 15, 29), isNull);
      expect(check(Prayer.dhuhr, 15, 30), FixedTimeWarning.afterPrayerWindow);
    });

    test('Jumuah ends at Asr, the same window as Friday Dhuhr', () {
      expect(check(Prayer.jumuah, 13, 0), isNull);
      expect(check(Prayer.jumuah, 15, 45), FixedTimeWarning.afterPrayerWindow);
    });

    test('Asr ends at Maghrib and Maghrib ends at Isha', () {
      expect(check(Prayer.asr, 18, 39), isNull);
      expect(check(Prayer.asr, 18, 40), FixedTimeWarning.afterPrayerWindow);
      expect(check(Prayer.maghrib, 20, 4), isNull);
      expect(check(Prayer.maghrib, 20, 5), FixedTimeWarning.afterPrayerWindow);
    });
  });

  group('Isha and midnight', () {
    test('a time after midnight belongs to the Isha window', () {
      expect(check(Prayer.isha, 0, 30), isNull);
      expect(check(Prayer.isha, 1, 0), isNull);
    });

    test('Isha is fine until the next Fajr and warns from then on', () {
      expect(check(Prayer.isha, 4, 13), isNull);
      expect(check(Prayer.isha, 4, 14), FixedTimeWarning.afterPrayerWindow);
      expect(check(Prayer.isha, 5, 0), FixedTimeWarning.afterPrayerWindow);
    });

    test('Isha set in the afternoon warns that it is before the adhan', () {
      expect(
        check(Prayer.isha, 17, 0),
        FixedTimeWarning.moreThanOneHourBeforeAdhan,
      );
    });

    test('an Isha time just before midnight is accepted', () {
      expect(check(Prayer.isha, 23, 59), isNull);
    });

    test('without the next day, Isha ends at the same Fajr a day later', () {
      expect(check(Prayer.isha, 4, 14, withNextDay: false), isNull);
      expect(
        check(Prayer.isha, 4, 15, withNextDay: false),
        FixedTimeWarning.afterPrayerWindow,
      );
    });

    test('a night Maghrib alarm after its window warns', () {
      expect(check(Prayer.maghrib, 2, 0), FixedTimeWarning.afterPrayerWindow);
    });
  });
}
