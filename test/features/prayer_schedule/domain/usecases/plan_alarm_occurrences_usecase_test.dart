import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/vacation_mode_config.dart';
import 'package:flutter_test/flutter_test.dart';

PrayerSchedule day(DateTime date) => PrayerSchedule(
  date: date,
  fajrTime: DateTime(date.year, date.month, date.day, 4, 40),
  sunriseTime: DateTime(date.year, date.month, date.day, 6, 5),
  dhuhrTime: DateTime(date.year, date.month, date.day, 12),
  asrTime: DateTime(date.year, date.month, date.day, 15, 20),
  maghribTime: DateTime(date.year, date.month, date.day, 17, 50),
  ishaTime: DateTime(date.year, date.month, date.day, 19, 10),
);

List<PrayerSchedule> month(DateTime start) => <PrayerSchedule>[
  for (int i = 0; i < 30; i++)
    day(DateTime(start.year, start.month, start.day + i)),
];

PrayerAlarm alarm(
  Prayer prayer, {
  bool enabled = true,
  AlarmTiming timing = AlarmTiming.atAdhan,
  AlarmStrictness strictness = AlarmStrictness.light,
}) {
  final PrayerAlarm base = PrayerAlarm.defaultFor(prayer);
  return PrayerAlarm.restore(
    prayer: prayer,
    isEnabled: enabled,
    timing: timing,
    strictness: prayer == Prayer.fajr ? AlarmStrictness.strict : strictness,
    challenge: strictness == AlarmStrictness.light && prayer != Prayer.fajr
        ? null
        : (base.challenge ?? AlarmChallenge.backup),
  ).getOrElse((f) => throw StateError('$f'));
}

List<PrayerAlarm> allAlarms({
  Set<Prayer> enabled = const <Prayer>{Prayer.fajr},
  Map<Prayer, AlarmTiming> timings = const <Prayer, AlarmTiming>{},
}) => <PrayerAlarm>[
  for (final Prayer p in Prayer.values)
    alarm(
      p,
      enabled: enabled.contains(p),
      timing: timings[p] ?? AlarmTiming.atAdhan,
    ),
];

void main() {
  const PlanAlarmOccurrencesUseCase planner = PlanAlarmOccurrencesUseCase();
  // Wednesday 2026-05-06.
  final DateTime now = DateTime(2026, 5, 6, 10);
  final List<PrayerSchedule> schedules = month(DateTime(2026, 5, 5));

  List<PlannedAlarmOccurrence> plan(
    List<PrayerAlarm> alarms, {
    VacationModeConfig? vacation,
    DateTime? at,
    List<PrayerSchedule>? days,
  }) => planner(
    alarms: alarms,
    schedules: days ?? schedules,
    vacation: vacation,
    now: at ?? now,
  ).getOrElse((f) => throw StateError('$f'));

  test('plans seven Fajr alarms for a week when only Fajr is on', () {
    final result = plan(allAlarms());
    expect(result.map((o) => o.prayer).toSet(), <Prayer>{Prayer.fajr});
    expect(result, hasLength(7));
    expect(result.first.scheduledAt, DateTime(2026, 5, 7, 4, 40));
  });

  test('skips an alarm time that has already passed today', () {
    final result = plan(
      allAlarms(enabled: <Prayer>{Prayer.dhuhr, Prayer.asr}),
      at: DateTime(2026, 5, 6, 13),
    );
    expect(result.first.prayer, Prayer.asr);
    expect(result.first.scheduledAt, DateTime(2026, 5, 6, 15, 20));
  });

  test('returns alarms sorted by time across prayers', () {
    final result = plan(
      allAlarms(enabled: <Prayer>{Prayer.fajr, Prayer.dhuhr, Prayer.isha}),
    );
    final times = result.map((o) => o.scheduledAt).toList();
    expect(times, orderedEquals(<DateTime>[...times]..sort()));
  });

  test('keeps nothing beyond seven days from now', () {
    final result = plan(allAlarms());
    expect(
      result.every(
        (o) => o.scheduledAt.isBefore(now.add(const Duration(days: 7))),
      ),
      isTrue,
    );
  });

  test('applies an offset before the adhan that crosses midnight', () {
    final days = <PrayerSchedule>[
      for (final d in month(DateTime(2026, 5, 5)))
        d.copyWith(
          fajrTime: DateTime(d.date.year, d.date.month, d.date.day, 0, 20),
        ),
    ];
    final result = plan(
      allAlarms(
        timings: <Prayer, AlarmTiming>{
          Prayer.fajr: const AlarmTiming.relative(
            direction: AdhanOffsetDirection.before,
            minutes: 30,
          ),
        },
      ),
      days: days,
    );
    expect(result.first.scheduledAt, DateTime(2026, 5, 6, 23, 50));
  });

  test('rings a fixed Dhuhr time on the same day as its adhan', () {
    final result = plan(
      allAlarms(
        enabled: <Prayer>{Prayer.dhuhr},
        timings: <Prayer, AlarmTiming>{
          Prayer.dhuhr: const AlarmTiming.fixed(hour: 13, minute: 15),
        },
      ),
    );
    expect(result.first.scheduledAt, DateTime(2026, 5, 6, 13, 15));
  });

  test('puts a fixed Isha time after midnight on the next calendar date', () {
    final result = plan(
      allAlarms(
        enabled: <Prayer>{Prayer.isha},
        timings: <Prayer, AlarmTiming>{
          Prayer.isha: const AlarmTiming.fixed(hour: 0, minute: 30),
        },
      ),
      at: DateTime(2026, 5, 6, 21),
    );
    expect(result.first.scheduledAt, DateTime(2026, 5, 7, 0, 30));
  });

  test(
    'keeps last night Isha-window alarm that lands after midnight today',
    () {
      final result = plan(
        allAlarms(
          enabled: <Prayer>{Prayer.isha},
          timings: <Prayer, AlarmTiming>{
            Prayer.isha: const AlarmTiming.fixed(hour: 0, minute: 30),
          },
        ),
        at: DateTime(2026, 5, 6, 0, 10),
      );
      expect(result.first.scheduledAt, DateTime(2026, 5, 6, 0, 30));
    },
  );

  test('keeps an Isha alarm offset past midnight that is still due', () {
    final days = <PrayerSchedule>[
      for (final d in schedules)
        d.copyWith(
          ishaTime: DateTime(d.date.year, d.date.month, d.date.day, 23, 30),
        ),
    ];
    final result = plan(
      allAlarms(
        enabled: <Prayer>{Prayer.isha},
        timings: <Prayer, AlarmTiming>{
          Prayer.isha: const AlarmTiming.relative(
            direction: AdhanOffsetDirection.after,
            minutes: 60,
          ),
        },
      ),
      at: DateTime(2026, 5, 6, 0, 10),
      days: days,
    );
    expect(result.first.scheduledAt, DateTime(2026, 5, 6, 0, 30));
  });

  test('plans at most one alarm per prayer per schedule day', () {
    final result = plan(
      allAlarms(
        enabled: <Prayer>{Prayer.isha},
        timings: <Prayer, AlarmTiming>{
          Prayer.isha: const AlarmTiming.fixed(hour: 0, minute: 30),
        },
      ),
    );
    final days = result.map((o) => o.scheduledAt.day).toSet();
    expect(days.length, result.length);
  });

  test('rings Jumuah only on Fridays and silences Dhuhr that day', () {
    final result = plan(
      allAlarms(enabled: <Prayer>{Prayer.dhuhr, Prayer.jumuah}),
    );
    final jumuah = result.where((o) => o.prayer == Prayer.jumuah).toList();
    expect(jumuah, hasLength(1));
    expect(jumuah.single.scheduledAt.weekday, DateTime.friday);
    final dhuhrOnFriday = result.where(
      (o) =>
          o.prayer == Prayer.dhuhr && o.scheduledAt.weekday == DateTime.friday,
    );
    expect(dhuhrOnFriday, isEmpty);
  });

  test('carries the strictness of each alarm', () {
    final alarms = <PrayerAlarm>[
      for (final p in Prayer.values)
        alarm(p, enabled: p == Prayer.asr, strictness: AlarmStrictness.medium),
    ];
    expect(plan(alarms).first.strictness, AlarmStrictness.medium);
  });

  test('plans nothing while every prayer is disabled', () {
    expect(plan(allAlarms(enabled: <Prayer>{})), isEmpty);
  });

  test('starts the window at vacation end and plans nothing before it', () {
    final end = DateTime(2026, 5, 20, 8);
    final result = plan(
      allAlarms(),
      vacation: VacationModeConfig(
        startDate: now,
        durationDays: 14,
        endDate: end,
      ),
      days: month(DateTime(2026, 5, 5)),
    );
    expect(result, hasLength(7));
    expect(result.first.scheduledAt.isAfter(end), isTrue);
  });

  test('ignores a vacation that already ended', () {
    final result = plan(
      allAlarms(),
      vacation: VacationModeConfig(
        startDate: DateTime(2026, 4, 1),
        durationDays: 3,
        endDate: DateTime(2026, 4, 4),
      ),
    );
    expect(result.first.scheduledAt, DateTime(2026, 5, 7, 4, 40));
  });

  test('keeps the clock time of a fixed alarm stable across a DST change', () {
    final start = DateTime(2026, 3, 5);
    final result = planner(
      alarms: allAlarms(
        timings: <Prayer, AlarmTiming>{
          Prayer.fajr: const AlarmTiming.fixed(hour: 4, minute: 30),
        },
      ),
      schedules: month(start),
      now: DateTime(2026, 3, 6),
    ).getOrElse((f) => throw StateError('$f'));
    expect(
      result.every(
        (o) => o.scheduledAt.hour == 4 && o.scheduledAt.minute == 30,
      ),
      isTrue,
    );
  });

  test('reports failure when the schedule does not cover the window', () {
    final result = planner(
      alarms: allAlarms(),
      schedules: <PrayerSchedule>[day(DateTime(2026, 5, 6))],
      now: now,
    );
    expect(result.isLeft(), isTrue);
  });
}
