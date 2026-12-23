import 'package:fajr_alarm/features/settings_and_streak/domain/entities/alarm_occurrence.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/streak_stats.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_alarm_completion_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/settle_missed_occurrences_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/in_memory_fakes.dart';

void main() {
  late InMemoryAlarmOccurrenceRepository ledger;
  late InMemorySettingsAndStreakRepository settings;
  late RecordAlarmCompletionUseCase useCase;

  final fajr = DateTime(2026, 11, 14, 5);

  Future<void> complete(DateTime at, {bool completed = true}) => useCase(
    timeToWakeSeconds: 60,
    isDryRun: false,
    completed: completed,
    completedAt: at,
  );

  setUp(() {
    ledger = InMemoryAlarmOccurrenceRepository();
    settings = InMemorySettingsAndStreakRepository(
      stats: const StreakStats(currentStreak: 3, longestStreak: 3),
    );
    useCase = RecordAlarmCompletionUseCase(settings, ledger);
  });

  test('the method that passed is kept with the occurrence', () async {
    await ledger.save(fajrAt(fajr));

    await useCase(
      timeToWakeSeconds: 60,
      isDryRun: false,
      completed: true,
      completedAt: DateTime(2026, 11, 14, 5, 3),
      method: CompletionMethod.math,
    );

    expect(ledger.all.single.method, CompletionMethod.math);
  });

  test('completion resolves the due occurrence and grows the streak', () async {
    await ledger.save(fajrAt(fajr));

    await complete(DateTime(2026, 11, 14, 5, 3));

    expect(ledger.all.single.status, OccurrenceStatus.completed);
    expect(settings.stats.currentStreak, 4);
  });

  test(
    'second completion for the same day does not grow the streak again',
    () async {
      await ledger.save(fajrAt(fajr));

      await complete(DateTime(2026, 11, 14, 5, 3));
      await complete(DateTime(2026, 11, 14, 5, 40));

      expect(settings.stats.currentStreak, 4);
      expect(settings.stats.completedAlarms, 1);
    },
  );

  test(
    'completion after midnight is attributed to the scheduled day',
    () async {
      await ledger.save(fajrAt(DateTime(2026, 11, 14, 23, 58)));
      await ledger.save(fajrAt(DateTime(2026, 11, 15, 5)));

      await complete(DateTime(2026, 11, 15, 0, 3));

      final byDay = {for (final e in ledger.all) e.scheduledAt.day: e.status};
      expect(byDay[14], OccurrenceStatus.completed);
      expect(byDay[15], OccurrenceStatus.pending);
    },
  );

  test('completed occurrence is not also settled as missed', () async {
    await ledger.save(fajrAt(fajr));
    await complete(DateTime(2026, 11, 14, 5, 3));

    await SettleMissedOccurrencesUseCase(ledger, settings)(
      now: DateTime(2026, 11, 15, 8),
    );

    expect(settings.stats.currentStreak, 4);
    expect(settings.stats.totalAlarms, 1);
  });

  test(
    'emergency override resolves the occurrence and is not also missed',
    () async {
      await ledger.save(fajrAt(fajr));
      await complete(DateTime(2026, 11, 14, 5, 3), completed: false);

      await SettleMissedOccurrencesUseCase(ledger, settings)(
        now: DateTime(2026, 11, 15, 8),
      );

      expect(ledger.all.single.status, OccurrenceStatus.overridden);
      expect(settings.stats.currentStreak, 0);
      expect(settings.stats.totalAlarms, 1);
    },
  );

  test(
    'alarm scheduled before the ledger existed still grows the streak',
    () async {
      await complete(DateTime(2026, 11, 14, 5, 3));

      expect(settings.stats.currentStreak, 4);
    },
  );

  test('legacy completion twice on one day grows the streak once', () async {
    await complete(DateTime(2026, 11, 14, 5, 3));
    await complete(DateTime(2026, 11, 14, 5, 30));

    expect(settings.stats.currentStreak, 4);
  });

  test('legacy completion during a frozen streak changes nothing', () async {
    settings.stats = settings.stats.copyWith(isFrozen: true);

    await complete(DateTime(2026, 11, 14, 5, 3));

    expect(settings.stats.currentStreak, 3);
    expect(settings.stats.totalAlarms, 0);
  });

  test('finishing another prayer leaves Fajr stats and ledger alone', () async {
    await ledger.save(fajrAt(fajr));

    await useCase(
      timeToWakeSeconds: 30,
      isDryRun: false,
      completed: true,
      completedAt: DateTime(2026, 11, 14, 12, 5),
      prayerId: 'dhuhr',
    );

    expect(settings.stats.currentStreak, 3);
    expect(settings.stats.totalAlarms, 0);
    expect(ledger.all.single.status, OccurrenceStatus.pending);
  });

  test('a later Dhuhr entry does not steal the Fajr completion', () async {
    await ledger.save(fajrAt(fajr));
    await ledger.save(
      AlarmOccurrence(
        prayerId: 'dhuhr',
        scheduledAt: DateTime(2026, 11, 14, 12),
      ),
    );

    await complete(DateTime(2026, 11, 14, 12, 10));

    final resolved = ledger.all.where((e) => !e.isPending).single;
    expect(resolved.prayerId, fajrPrayerId);
  });
}
