import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_window.dart';

/// Why a fixed alarm time is suspicious. The alarm is still accepted.
enum FixedTimeWarning { moreThanOneHourBeforeAdhan, afterPrayerWindow }

/// Decides whether a fixed clock time deserves a warning for [prayer] on [day].
///
/// A clock time has no date, so it is placed on the day before, the same day
/// and the day after; it is fine when any placement falls from one hour before
/// the adhan up to (excluding) the end of the prayer window. This is what puts
/// times after midnight inside Isha's window.
class FixedTimeWarningRule {
  const FixedTimeWarningRule();

  static const Duration allowedLead = Duration(hours: 1);

  FixedTimeWarning? evaluate({
    required Prayer prayer,
    required FixedTime time,
    required PrayerSchedule day,
    PrayerSchedule? nextDay,
  }) {
    final PrayerWindow window = PrayerWindow.of(prayer, day, nextDay: nextDay);
    final DateTime earliest = window.start.subtract(allowedLead);

    final List<DateTime> placements = <DateTime>[
      for (final int offset in const <int>[-1, 0, 1])
        DateTime(
          day.date.year,
          day.date.month,
          day.date.day + offset,
          time.hour,
          time.minute,
        ),
    ];

    final bool fitsWindow = placements.any(
      (DateTime t) => !t.isBefore(earliest) && t.isBefore(window.end),
    );
    if (fitsWindow) {
      return null;
    }

    final DateTime nearest = placements.reduce(
      (DateTime a, DateTime b) =>
          a.difference(window.start).abs() <= b.difference(window.start).abs()
          ? a
          : b,
    );
    return nearest.isBefore(window.start)
        ? FixedTimeWarning.moreThanOneHourBeforeAdhan
        : FixedTimeWarning.afterPrayerWindow;
  }
}
