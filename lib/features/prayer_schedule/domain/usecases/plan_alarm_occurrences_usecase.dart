import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_window.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/rules/friday_rule.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/vacation_mode_config.dart';
import 'package:fpdart/fpdart.dart';

/// One real alarm the platform must hold: a prayer, the moment it rings and
/// how strict it is.
class PlannedAlarmOccurrence {
  const PlannedAlarmOccurrence({
    required this.prayer,
    required this.scheduledAt,
    required this.strictness,
  });

  final Prayer prayer;
  final DateTime scheduledAt;
  final AlarmStrictness strictness;

  @override
  bool operator ==(Object other) =>
      other is PlannedAlarmOccurrence &&
      other.prayer == prayer &&
      other.scheduledAt == scheduledAt &&
      other.strictness == strictness;

  @override
  int get hashCode => Object.hash(prayer, scheduledAt, strictness);

  @override
  String toString() => 'PlannedAlarmOccurrence($prayer, $scheduledAt)';
}

/// Works out every alarm that should exist for the next seven days.
///
/// The window starts at [now], or at the end of an active vacation, so alarms
/// come back after a vacation even if the app is never opened. Each occurrence
/// belongs to one schedule day. A fixed clock time is placed on the day before,
/// the same day or the day after that schedule day, whichever lands inside the
/// prayer window (this is what puts a fixed Isha time after midnight on the
/// next calendar date, as in [FixedTimeWarningRule]); when none fits it stays
/// on the schedule day itself.
class PlanAlarmOccurrencesUseCase {
  const PlanAlarmOccurrencesUseCase();

  static const int windowDays = 7;
  static const Duration _fixedLead = Duration(hours: 1);

  /// First moment an alarm may ring.
  static DateTime windowStart({
    required DateTime now,
    VacationModeConfig? vacation,
  }) {
    if (vacation != null && now.isBefore(vacation.endDate)) {
      return vacation.endDate;
    }
    return now;
  }

  /// Schedule days that must exist before [call] can plan the window.
  /// The day before the window is needed only for a fixed Isha time that falls
  /// after midnight.
  static List<DateTime> requiredDays({
    required List<PrayerAlarm> alarms,
    required DateTime start,
  }) {
    final DateTime first = DateTime(start.year, start.month, start.day);
    final bool needsPreviousDay = alarms.any(
      (PrayerAlarm a) =>
          a.isEnabled &&
          a.prayer == Prayer.isha &&
          a.timing is FixedTime &&
          (a.timing as FixedTime).hour < 12,
    );
    return <DateTime>[
      if (needsPreviousDay) DateTime(first.year, first.month, first.day - 1),
      for (int i = 0; i <= windowDays; i++)
        DateTime(first.year, first.month, first.day + i),
    ];
  }

  Either<Failure, List<PlannedAlarmOccurrence>> call({
    required List<PrayerAlarm> alarms,
    required List<PrayerSchedule> schedules,
    required DateTime now,
    VacationModeConfig? vacation,
  }) {
    final List<PrayerAlarm> enabled = alarms
        .where((PrayerAlarm a) => a.isEnabled)
        .toList(growable: false);
    if (enabled.isEmpty) {
      return const Right(<PlannedAlarmOccurrence>[]);
    }

    final DateTime start = windowStart(now: now, vacation: vacation);
    final DateTime end = start.add(const Duration(days: windowDays));
    final Map<DateTime, PrayerSchedule> byDay = <DateTime, PrayerSchedule>{
      for (final PrayerSchedule s in schedules)
        DateTime(s.date.year, s.date.month, s.date.day): s,
    };
    final bool covered = requiredDays(
      alarms: enabled,
      start: start,
    ).every(byDay.containsKey);
    if (!covered) {
      return const Left(
        Failure.cache(message: 'Cached prayer schedule does not cover 7 days.'),
      );
    }

    final bool isJumuahEnabled = alarms.any(
      (PrayerAlarm a) => a.prayer == Prayer.jumuah && a.isEnabled,
    );
    final DateTime firstDay = DateTime(start.year, start.month, start.day);
    final List<PlannedAlarmOccurrence> planned = <PlannedAlarmOccurrence>[];

    for (int i = -1; i <= windowDays; i++) {
      final DateTime date = DateTime(
        firstDay.year,
        firstDay.month,
        firstDay.day + i,
      );
      final PrayerSchedule? day = byDay[date];
      if (day == null) {
        continue;
      }
      final PrayerSchedule? nextDay =
          byDay[DateTime(date.year, date.month, date.day + 1)];
      for (final PrayerAlarm alarm in enabled) {
        if (!alarmRingsOn(
          prayer: alarm.prayer,
          date: date,
          isJumuahEnabled: isJumuahEnabled,
        )) {
          continue;
        }
        final DateTime? at = _timeOf(alarm, day, nextDay);
        if (at != null && at.isAfter(start) && at.isBefore(end)) {
          planned.add(
            PlannedAlarmOccurrence(
              prayer: alarm.prayer,
              scheduledAt: at,
              strictness: alarm.strictness,
            ),
          );
        }
      }
    }

    planned.sort((PlannedAlarmOccurrence a, PlannedAlarmOccurrence b) {
      final int byTime = a.scheduledAt.compareTo(b.scheduledAt);
      return byTime != 0 ? byTime : a.prayer.index.compareTo(b.prayer.index);
    });
    return Right(List<PlannedAlarmOccurrence>.unmodifiable(planned));
  }

  DateTime? _timeOf(
    PrayerAlarm alarm,
    PrayerSchedule day,
    PrayerSchedule? nextDay,
  ) {
    final DateTime? adhan = day.adhanOf(alarm.prayer);
    if (adhan == null) {
      return null;
    }
    return switch (alarm.timing) {
      RelativeToAdhan(:final direction, :final minutes) => switch (direction) {
        AdhanOffsetDirection.before => adhan.subtract(
          Duration(minutes: minutes),
        ),
        AdhanOffsetDirection.at => adhan,
        AdhanOffsetDirection.after => adhan.add(Duration(minutes: minutes)),
      },
      FixedTime() => _placeFixed(
        alarm.timing as FixedTime,
        PrayerWindow.of(alarm.prayer, day, nextDay: nextDay),
        day.date,
      ),
    };
  }

  DateTime _placeFixed(FixedTime time, PrayerWindow window, DateTime date) {
    final DateTime earliest = window.start.subtract(_fixedLead);
    DateTime at(int dayOffset) => DateTime(
      date.year,
      date.month,
      date.day + dayOffset,
      time.hour,
      time.minute,
    );
    for (final int offset in const <int>[-1, 0, 1]) {
      final DateTime candidate = at(offset);
      if (!candidate.isBefore(earliest) && candidate.isBefore(window.end)) {
        return candidate;
      }
    }
    return at(0);
  }
}
