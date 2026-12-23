import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/settings_and_streak/data/repositories/ledger_alarm_platform_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_scheduled_occurrences_usecase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

import '../support/in_memory_fakes.dart';

class FakeAlarmPlatform extends Fake implements AlarmPlatformRepository {
  bool failScheduling = false;
  final List<List<PlannedAlarmOccurrence>> synced = [];
  final List<DateTime> dryRuns = [];

  @override
  Future<Either<Failure, Unit>> syncAlarms(
    List<PlannedAlarmOccurrence> alarms,
  ) async {
    if (failScheduling) {
      return const Left(Failure.platform(message: 'boom'));
    }
    synced.add(alarms);
    return const Right(unit);
  }

  @override
  Future<Either<Failure, Unit>> scheduleDryRunAlarm({
    required DateTime scheduledAt,
  }) async {
    dryRuns.add(scheduledAt);
    return const Right(unit);
  }
}

PlannedAlarmOccurrence planned(Prayer prayer, DateTime at) =>
    PlannedAlarmOccurrence(
      prayer: prayer,
      scheduledAt: at,
      strictness: AlarmStrictness.light,
    );

void main() {
  late InMemoryAlarmOccurrenceRepository ledger;
  late FakeAlarmPlatform platform;
  late LedgerAlarmPlatformRepository repository;
  var now = DateTime(2026, 11, 14, 22);

  setUp(() {
    now = DateTime(2026, 11, 14, 22);
    ledger = InMemoryAlarmOccurrenceRepository();
    platform = FakeAlarmPlatform();
    repository = LedgerAlarmPlatformRepository(
      inner: platform,
      recordScheduled: RecordScheduledOccurrencesUseCase(
        ledger,
        InMemorySettingsAndStreakRepository(),
      ),
      now: () => now,
    );
  });

  test('every Fajr of a synced window is recorded in the ledger', () async {
    await repository.syncAlarms([
      planned(Prayer.fajr, DateTime(2026, 11, 15, 5)),
      planned(Prayer.fajr, DateTime(2026, 11, 16, 5)),
    ]);

    expect(ledger.all, [
      fajrAt(DateTime(2026, 11, 15, 5)),
      fajrAt(DateTime(2026, 11, 16, 5)),
    ]);
  });

  test(
    'other prayers are sent to the platform but not to the ledger',
    () async {
      await repository.syncAlarms([
        planned(Prayer.dhuhr, DateTime(2026, 11, 15, 12)),
        planned(Prayer.fajr, DateTime(2026, 11, 15, 5)),
      ]);

      expect(platform.synced.single, hasLength(2));
      expect(ledger.all, [fajrAt(DateTime(2026, 11, 15, 5))]);
    },
  );

  test('dry-run schedule is forwarded and not recorded', () async {
    await repository.scheduleDryRunAlarm(
      scheduledAt: DateTime(2026, 11, 14, 22, 1),
    );

    expect(platform.dryRuns, hasLength(1));
    expect(ledger.all, isEmpty);
  });

  test('platform sync failure is not recorded', () async {
    platform.failScheduling = true;

    final result = await repository.syncAlarms([
      planned(Prayer.fajr, DateTime(2026, 11, 15, 5)),
    ]);

    expect(result.isLeft(), isTrue);
    expect(ledger.all, isEmpty);
  });

  test(
    'turning Fajr off before it is due removes its future entries',
    () async {
      await repository.syncAlarms([
        planned(Prayer.fajr, DateTime(2026, 11, 15, 5)),
      ]);

      await repository.syncAlarms(const []);

      expect(ledger.all, isEmpty);
    },
  );

  test('syncing after the alarm was due keeps the entry', () async {
    await repository.syncAlarms([
      planned(Prayer.fajr, DateTime(2026, 11, 15, 5)),
    ]);
    now = DateTime(2026, 11, 15, 9);

    await repository.syncAlarms(const []);

    expect(ledger.all, hasLength(1));
  });
}
