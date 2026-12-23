import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fixed_time_warning.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_window.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/rules/close_alarms_rule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/vacation_mode_config.dart';

/// What the screens show about one alarm. All fields are null when the cached
/// schedule cannot place it.
class AlarmPreview {
  const AlarmPreview({this.ringAt, this.adhanAt, this.warning, this.windowEnd});

  final DateTime? ringAt;
  final DateTime? adhanAt;
  final FixedTimeWarning? warning;
  final DateTime? windowEnd;
}

/// Read-only answers about alarm times, built on the same plan that is sent to
/// the platform so the screens never disagree with what rings.
class PreviewPrayerAlarmsUseCase {
  const PreviewPrayerAlarmsUseCase({
    this._plan = const PlanAlarmOccurrencesUseCase(),
    this._warningRule = const FixedTimeWarningRule(),
  });

  final PlanAlarmOccurrencesUseCase _plan;
  final FixedTimeWarningRule _warningRule;

  /// When [alarm] would next ring if it were on. [alarms] tells whether Jumuah
  /// silences Dhuhr.
  AlarmPreview call({
    required PrayerAlarm alarm,
    required List<PrayerAlarm> alarms,
    required List<PrayerSchedule> schedules,
    required DateTime now,
  }) {
    final List<PrayerAlarm> considered = <PrayerAlarm>[
      alarm.withEnabled(isEnabled: true),
      ...alarms.where(
        (PrayerAlarm a) =>
            a.prayer == Prayer.jumuah && alarm.prayer == Prayer.dhuhr,
      ),
    ];
    // A weekly alarm can fall just past the 7-day window on its own weekday.
    final DateTime? ringAt =
        _first(considered, alarm.prayer, schedules, now) ??
        _first(
          considered,
          alarm.prayer,
          schedules,
          now.add(const Duration(days: 1)),
        );
    if (ringAt == null) {
      return const AlarmPreview();
    }
    final PrayerSchedule? day = _dayOf(alarm.prayer, ringAt, schedules);
    if (day == null) {
      return AlarmPreview(ringAt: ringAt);
    }
    final PrayerSchedule? nextDay = _scheduleOn(
      DateTime(day.date.year, day.date.month, day.date.day + 1),
      schedules,
    );
    final AlarmTiming timing = alarm.timing;
    return AlarmPreview(
      ringAt: ringAt,
      adhanAt: day.adhanOf(alarm.prayer),
      windowEnd: PrayerWindow.of(alarm.prayer, day, nextDay: nextDay).end,
      warning: timing is FixedTime
          ? _warningRule.evaluate(
              prayer: alarm.prayer,
              time: timing,
              day: day,
              nextDay: nextDay,
            )
          : null,
    );
  }

  /// The first alarm that will actually ring.
  PlannedAlarmOccurrence? next({
    required List<PrayerAlarm> alarms,
    required List<PrayerSchedule> schedules,
    required DateTime now,
    VacationModeConfig? vacation,
  }) => _planned(alarms, schedules, now, vacation).firstOrNull;

  /// Other enabled alarms ringing too close to [prayer]'s.
  List<Prayer> closeTo({
    required Prayer prayer,
    required List<PrayerAlarm> alarms,
    required List<PrayerSchedule> schedules,
    required DateTime now,
  }) => prayersCloseTo(prayer, _planned(alarms, schedules, now, null));

  List<PlannedAlarmOccurrence> _planned(
    List<PrayerAlarm> alarms,
    List<PrayerSchedule> schedules,
    DateTime now,
    VacationModeConfig? vacation,
  ) => _plan(
    alarms: alarms,
    schedules: schedules,
    now: now,
    vacation: vacation,
  ).getOrElse((_) => const <PlannedAlarmOccurrence>[]);

  DateTime? _first(
    List<PrayerAlarm> alarms,
    Prayer prayer,
    List<PrayerSchedule> schedules,
    DateTime now,
  ) => _planned(alarms, schedules, now, null)
      .where((PlannedAlarmOccurrence o) => o.prayer == prayer)
      .firstOrNull
      ?.scheduledAt;

  PrayerSchedule? _dayOf(
    Prayer prayer,
    DateTime ringAt,
    List<PrayerSchedule> schedules,
  ) {
    PrayerSchedule? nearest;
    Duration? gap;
    for (final PrayerSchedule day in schedules) {
      final DateTime? adhan = day.adhanOf(prayer);
      if (adhan == null) {
        continue;
      }
      final Duration distance = adhan.difference(ringAt).abs();
      if (gap == null || distance < gap) {
        nearest = day;
        gap = distance;
      }
    }
    return nearest;
  }

  PrayerSchedule? _scheduleOn(DateTime date, List<PrayerSchedule> schedules) =>
      schedules
          .where(
            (PrayerSchedule s) =>
                s.date.year == date.year &&
                s.date.month == date.month &&
                s.date.day == date.day,
          )
          .firstOrNull;
}
