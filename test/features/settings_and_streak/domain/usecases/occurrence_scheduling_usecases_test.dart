import 'package:fajr_alarm/features/settings_and_streak/domain/entities/alarm_occurrence.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/user_settings.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/vacation_mode_config.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/cancel_future_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_scheduled_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/settle_missed_occurrences_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/in_memory_fakes.dart';

void main() {
  late InMemoryAlarmOccurrenceRepository ledger;
  late InMemorySettingsAndStreakRepository settings;
  late RecordScheduledOccurrencesUseCase record;
  late CancelFutureOccurrencesUseCase cancelFuture;

  final now = DateTime(2026, 11, 14, 22);

  Future<void> scheduleAll(List<DateTime> times) =>
      record(prayerId: fajrPrayerId, scheduledTimes: times, now: now);

  Future<void> schedule(DateTime at) => scheduleAll([at]);

  setUp(() {
    ledger = InMemoryAlarmOccurrenceRepository();
    settings = InMemorySettingsAndStreakRepository();
    cancelFuture = CancelFutureOccurrencesUseCase(ledger);
    record = RecordScheduledOccurrencesUseCase(ledger, settings);
  });

  test('scheduled real alarm enters the ledger as pending', () async {
    await schedule(DateTime(2026, 11, 15, 5));

    expect(ledger.all, [fajrAt(DateTime(2026, 11, 15, 5))]);
  });

  test('every Fajr of the window enters the ledger, one per day', () async {
    await scheduleAll([
      DateTime(2026, 11, 15, 5),
      DateTime(2026, 11, 16, 5),
      DateTime(2026, 11, 17, 5),
    ]);

    expect(ledger.all, hasLength(3));
  });

  test('a later sync keeps identical entries and adds the new day', () async {
    await scheduleAll([DateTime(2026, 11, 15, 5), DateTime(2026, 11, 16, 5)]);

    await scheduleAll([DateTime(2026, 11, 16, 5), DateTime(2026, 11, 17, 5)]);

    expect(
      ledger.all.map((e) => e.scheduledAt),
      unorderedEquals([DateTime(2026, 11, 16, 5), DateTime(2026, 11, 17, 5)]),
    );
  });

  test('a pending occurrence that already rang is not replaced', () async {
    await ledger.save(fajrAt(DateTime(2026, 11, 14, 5)));

    await schedule(DateTime(2026, 11, 14, 23));

    expect(ledger.all, [fajrAt(DateTime(2026, 11, 14, 5))]);
  });

  test('an empty plan drops future entries but keeps a due miss', () async {
    await ledger.save(fajrAt(DateTime(2026, 11, 14, 5)));
    await schedule(DateTime(2026, 11, 15, 5));

    await scheduleAll(const []);

    expect(ledger.all, [fajrAt(DateTime(2026, 11, 14, 5))]);
  });

  test(
    'rescheduling the same day replaces the entry without a phantom',
    () async {
      await schedule(DateTime(2026, 11, 15, 5));
      await schedule(DateTime(2026, 11, 15, 5, 30));

      expect(ledger.all, [fajrAt(DateTime(2026, 11, 15, 5, 30))]);
    },
  );

  test('rescheduling to another day removes the old future entry', () async {
    await schedule(DateTime(2026, 11, 15, 5));
    await schedule(DateTime(2026, 11, 16, 5));

    expect(ledger.all, [fajrAt(DateTime(2026, 11, 16, 5))]);
  });

  test(
    'already resolved occurrence of the same day is not resurrected',
    () async {
      await ledger.save(
        fajrAt(DateTime(2026, 11, 15, 5), OccurrenceStatus.completed),
      );

      await schedule(DateTime(2026, 11, 15, 6));

      expect(ledger.all.single.status, OccurrenceStatus.completed);
    },
  );

  test('alarm scheduled inside vacation is not recorded', () async {
    settings.settings = UserSettings(
      vacationMode: VacationModeConfig(
        startDate: DateTime(2026, 11, 14),
        durationDays: 5,
        endDate: DateTime(2026, 11, 19),
      ),
    );

    await schedule(DateTime(2026, 11, 15, 5));

    expect(ledger.all, isEmpty);
  });

  test('alarm scheduled after vacation ends is recorded', () async {
    settings.settings = UserSettings(
      vacationMode: VacationModeConfig(
        startDate: DateTime(2026, 11, 14),
        durationDays: 1,
        endDate: DateTime(2026, 11, 15),
      ),
    );

    await schedule(DateTime(2026, 11, 16, 5));

    expect(ledger.all, hasLength(1));
  });

  test('turning the alarm off before it is due leaves no miss', () async {
    await schedule(DateTime(2026, 11, 15, 5));

    await cancelFuture(prayerId: fajrPrayerId, now: now);
    final settle = SettleMissedOccurrencesUseCase(ledger, settings);
    await settle(now: DateTime(2026, 11, 16, 8));

    expect(ledger.all, isEmpty);
    expect(settings.stats.totalAlarms, 0);
  });

  test('turning the alarm off after it was due keeps the miss', () async {
    await ledger.save(fajrAt(DateTime(2026, 11, 14, 5)));

    await cancelFuture(prayerId: fajrPrayerId, now: now);
    final settle = SettleMissedOccurrencesUseCase(ledger, settings);
    await settle(now: DateTime(2026, 11, 15, 8));

    expect(settings.stats.totalAlarms, 1);
    expect(settings.stats.currentStreak, 0);
  });

  test('cancelling one prayer leaves other prayers untouched', () async {
    await ledger.save(
      AlarmOccurrence(prayerId: 'dhuhr', scheduledAt: _tomorrowNoon),
    );

    await cancelFuture(prayerId: fajrPrayerId, now: now);

    expect(ledger.all, hasLength(1));
  });
}

final _tomorrowNoon = DateTime(2026, 11, 15, 12);
