import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/prayer_result.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/streak_stats.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/user_settings.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/vacation_mode_config.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/get_other_prayer_summaries_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_scheduled_prayer_results_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/settle_missed_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/settle_missed_prayer_results_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/in_memory_fakes.dart';

PrayerResult result(
  DateTime at, {
  Prayer prayer = Prayer.asr,
  AlarmStrictness strictness = AlarmStrictness.strict,
  AlarmOutcome? outcome,
}) => PrayerResult(
  prayer: prayer,
  scheduledAt: at,
  strictness: strictness,
  outcome: outcome,
);

PlannedAlarmOccurrence planned(Prayer prayer, DateTime at) =>
    PlannedAlarmOccurrence(
      prayer: prayer,
      scheduledAt: at,
      strictness: AlarmStrictness.medium,
    );

void main() {
  late InMemoryPrayerResultRepository history;
  late InMemorySettingsAndStreakRepository settings;
  final now = DateTime(2026, 12, 23, 18);
  final yesterday = DateTime(2026, 12, 22, 14, 45);
  final tomorrow = DateTime(2026, 12, 24, 14, 45);

  VacationModeConfig vacation(DateTime start, DateTime end) =>
      VacationModeConfig(startDate: start, durationDays: 3, endDate: end);

  setUp(() {
    history = InMemoryPrayerResultRepository();
    settings = InMemorySettingsAndStreakRepository();
  });

  group('recording scheduled alarms', () {
    Future<void> sync(List<PlannedAlarmOccurrence> alarms) async {
      final useCase = RecordScheduledPrayerResultsUseCase(history, settings);
      expect((await useCase(alarms: alarms, now: now)).isRight(), isTrue);
    }

    test('keeps the upcoming non-Fajr alarms with their level', () async {
      await sync([
        planned(Prayer.fajr, DateTime(2026, 12, 24, 5)),
        planned(Prayer.asr, tomorrow),
      ]);

      expect(history.all, [
        result(tomorrow, strictness: AlarmStrictness.medium),
      ]);
    });

    test('drops a future alarm that is no longer scheduled', () async {
      history.add(result(tomorrow));

      await sync([]);

      expect(history.all, isEmpty);
    });

    test('keeps an alarm already due when it is rescheduled', () async {
      history.add(result(yesterday));

      await sync([]);

      expect(history.all, [result(yesterday)]);
    });

    test('records nothing during a vacation', () async {
      settings.settings = UserSettings(
        vacationMode: vacation(now, DateTime(2026, 12, 26)),
      );
      history.add(result(tomorrow));

      await sync([planned(Prayer.asr, tomorrow)]);

      expect(history.all, isEmpty);
    });

    test('a history failure is returned', () async {
      history.failure = const Failure.cache(message: 'disk');
      final useCase = RecordScheduledPrayerResultsUseCase(history, settings);

      final outcome = await useCase(alarms: const [], now: now);

      expect(outcome.isLeft(), isTrue);
    });
  });

  group('settling missed alarms', () {
    Future<void> settle({bool isAlarmActive = false}) async {
      final useCase = SettleMissedPrayerResultsUseCase(history, settings);
      final outcome = await useCase(now: now, isAlarmActive: isAlarmActive);
      expect(outcome.isRight(), isTrue);
    }

    AlarmOutcome? outcomeOf(DateTime at) =>
        history.all.singleWhere((r) => r.scheduledAt == at).outcome;

    for (final level in [AlarmStrictness.strict, AlarmStrictness.medium]) {
      test(
        'an unanswered ${level.name} alarm of a past day is missed',
        () async {
          history.add(result(yesterday, strictness: level));

          await settle();

          expect(outcomeOf(yesterday), AlarmOutcome.missed);
        },
      );
    }

    test('a light alarm is never missed', () async {
      history.add(result(yesterday, strictness: AlarmStrictness.light));

      await settle();

      expect(outcomeOf(yesterday), isNull);
    });

    test("today's alarm is left open until the day ends", () async {
      final earlier = DateTime(2026, 12, 23, 12);
      history.add(result(earlier));

      await settle();

      expect(outcomeOf(earlier), isNull);
    });

    test('the alarm ringing right now is left alone', () async {
      history.add(result(yesterday));

      await settle(isAlarmActive: true);

      expect(outcomeOf(yesterday), isNull);
    });

    test('an alarm inside a vacation is not missed', () async {
      settings.settings = UserSettings(
        vacationMode: vacation(DateTime(2026, 12, 21), DateTime(2026, 12, 25)),
      );
      history.add(result(yesterday));

      await settle();

      expect(outcomeOf(yesterday), isNull);
    });

    test('opening the app settles them and keeps the Fajr streak', () async {
      settings.stats = const StreakStats(currentStreak: 4);
      history.add(result(yesterday));

      await SettleMissedOccurrencesUseCase(
        InMemoryAlarmOccurrenceRepository(),
        settings,
        SettleMissedPrayerResultsUseCase(history, settings),
      )(now: now);

      expect(outcomeOf(yesterday), AlarmOutcome.missed);
      expect(settings.stats, const StreakStats(currentStreak: 4));
    });
  });

  group('summaries', () {
    Future<List<PrayerHistorySummary>> summaries() async {
      final useCase = GetOtherPrayerSummariesUseCase(
        results: history,
        now: () => now,
      );
      return (await useCase()).getOrElse((f) => fail(f.message));
    }

    void addDays(List<AlarmOutcome?> outcomes, {Prayer prayer = Prayer.asr}) {
      for (var i = 0; i < outcomes.length; i++) {
        history.add(
          result(
            DateTime(2026, 12, 20 - i, 14),
            prayer: prayer,
            outcome: outcomes[i],
          ),
        );
      }
    }

    test(
      'counts completions out of completed, missed and overridden',
      () async {
        addDays([
          AlarmOutcome.completed,
          AlarmOutcome.missed,
          AlarmOutcome.overridden,
          null,
        ]);

        expect(await summaries(), const [
          PrayerHistorySummary(prayer: Prayer.asr, completed: 1, total: 3),
        ]);
      },
    );

    test(
      'a prayer that became light keeps only its strict or medium results',
      () async {
        addDays([AlarmOutcome.stopped, AlarmOutcome.completed]);

        expect(await summaries(), const [
          PrayerHistorySummary(prayer: Prayer.asr, completed: 1, total: 1),
        ]);
      },
    );

    test('a prayer with only light results has no line', () async {
      addDays([AlarmOutcome.stopped]);

      expect(await summaries(), isEmpty);
    });

    test('results older than 30 days are not counted', () async {
      history.add(
        result(DateTime(2026, 11, 23, 14), outcome: AlarmOutcome.completed),
      );

      expect(await summaries(), isEmpty);
    });

    test('prayers come in the order of the day', () async {
      addDays([AlarmOutcome.completed], prayer: Prayer.isha);
      addDays([AlarmOutcome.missed], prayer: Prayer.dhuhr);

      expect((await summaries()).map((s) => s.prayer), [
        Prayer.dhuhr,
        Prayer.isha,
      ]);
    });
  });
}
