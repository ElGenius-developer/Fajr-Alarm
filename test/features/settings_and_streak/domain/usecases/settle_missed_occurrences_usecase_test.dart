import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/alarm_occurrence.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/streak_stats.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/settle_missed_occurrences_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../alarm_ringing/support/session_fakes.dart';
import '../../support/in_memory_fakes.dart';

void main() {
  late InMemoryAlarmOccurrenceRepository ledger;
  late InMemorySettingsAndStreakRepository settings;
  late SettleMissedOccurrencesUseCase useCase;

  setUp(() {
    ledger = InMemoryAlarmOccurrenceRepository();
    settings = InMemorySettingsAndStreakRepository(
      stats: const StreakStats(
        currentStreak: 6,
        longestStreak: 9,
        totalAlarms: 10,
        completedAlarms: 8,
      ),
    );
    useCase = SettleMissedOccurrencesUseCase(ledger, settings);
  });

  test('unanswered Fajr from a finished day resets the streak', () async {
    await ledger.save(fajrAt(DateTime(2026, 11, 14, 5)));

    final result = await useCase(now: DateTime(2026, 11, 15, 8));

    expect(result.getOrElse((_) => -1), 1);
    expect(settings.stats.currentStreak, 0);
    expect(settings.stats.longestStreak, 9);
    expect(settings.stats.totalAlarms, 11);
    expect(settings.stats.completedAlarms, 8);
  });

  test('occurrence whose day has not ended is left pending', () async {
    await ledger.save(fajrAt(DateTime(2026, 11, 15, 5)));

    final result = await useCase(now: DateTime(2026, 11, 15, 23, 59));

    expect(result.getOrElse((_) => -1), 0);
    expect(settings.stats.currentStreak, 6);
    expect(ledger.all.single.status, OccurrenceStatus.pending);
  });

  test('day ending minutes after the alarm still settles it', () async {
    await ledger.save(fajrAt(DateTime(2026, 11, 14, 23, 50)));

    await useCase(now: DateTime(2026, 11, 15, 0, 5));

    expect(settings.stats.currentStreak, 0);
  });

  test('settling twice records each occurrence only once', () async {
    await ledger.save(fajrAt(DateTime(2026, 11, 14, 5)));

    await useCase(now: DateTime(2026, 11, 15, 8));
    await useCase(now: DateTime(2026, 11, 16, 8));

    expect(settings.stats.totalAlarms, 11);
  });

  test('several missed days each count as one not-completed alarm', () async {
    await ledger.save(fajrAt(DateTime(2026, 11, 12, 5)));
    await ledger.save(fajrAt(DateTime(2026, 11, 13, 5)));
    await ledger.save(fajrAt(DateTime(2026, 11, 14, 5)));

    final result = await useCase(now: DateTime(2026, 11, 15, 8));

    expect(result.getOrElse((_) => -1), 3);
    expect(settings.stats.totalAlarms, 13);
  });

  test(
    'completed and overridden occurrences are not settled as missed',
    () async {
      await ledger.save(
        fajrAt(DateTime(2026, 11, 13, 5), OccurrenceStatus.completed),
      );
      await ledger.save(
        fajrAt(DateTime(2026, 11, 14, 5), OccurrenceStatus.overridden),
      );

      final result = await useCase(now: DateTime(2026, 11, 15, 8));

      expect(result.getOrElse((_) => -1), 0);
      expect(settings.stats.currentStreak, 6);
    },
  );

  test('alarm still ringing past midnight is not settled', () async {
    await ledger.save(fajrAt(DateTime(2026, 11, 14, 23, 58)));

    final result = await useCase(
      now: DateTime(2026, 11, 15, 0, 2),
      isAlarmActive: true,
    );

    expect(result.getOrElse((_) => -1), 0);
    expect(settings.stats.currentStreak, 6);
    expect(ledger.all.single.status, OccurrenceStatus.pending);
  });

  test('active alarm spares only the latest due occurrence', () async {
    await ledger.save(fajrAt(DateTime(2026, 11, 13, 5)));
    await ledger.save(fajrAt(DateTime(2026, 11, 14, 23, 58)));

    final result = await useCase(
      now: DateTime(2026, 11, 15, 0, 2),
      isAlarmActive: true,
    );

    expect(result.getOrElse((_) => -1), 1);
    expect(settings.stats.currentStreak, 0);
  });

  test('future occurrence is never settled', () async {
    await ledger.save(fajrAt(DateTime(2026, 11, 16, 5)));

    final result = await useCase(now: DateTime(2026, 11, 15, 8));

    expect(result.getOrElse((_) => -1), 0);
  });

  test('each missed day is also reported to the history once', () async {
    final outcomes = RecordingOutcomes();
    final ledger = InMemoryAlarmOccurrenceRepository();
    await ledger.save(fajrAt(DateTime(2026, 11, 13, 5)));
    final settle = SettleMissedOccurrencesUseCase(
      ledger,
      InMemorySettingsAndStreakRepository(),
      null,
      outcomes,
    );

    await settle(now: DateTime(2026, 11, 15, 8));
    await settle(now: DateTime(2026, 11, 15, 9));

    expect(outcomes.records, [
      (Prayer.fajr, DateTime(2026, 11, 13, 5), AlarmOutcome.missed),
    ]);
  });
}
