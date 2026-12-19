import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/settings_and_streak/data/repositories/ledger_alarm_platform_repository.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/cancel_future_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_scheduled_occurrence_usecase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

import '../support/in_memory_fakes.dart';

class FakeAlarmPlatform extends Fake implements AlarmPlatformRepository {
  bool failScheduling = false;

  @override
  Future<Either<Failure, Unit>> scheduleAlarm({
    required DateTime scheduledAt,
    required bool isDryRun,
  }) async => failScheduling
      ? const Left(Failure.platform(message: 'boom'))
      : const Right(unit);

  @override
  Future<Either<Failure, Unit>> cancelNextFajrAlarm() async =>
      const Right(unit);
}

void main() {
  late InMemoryAlarmOccurrenceRepository ledger;
  late FakeAlarmPlatform platform;
  late LedgerAlarmPlatformRepository repository;
  var now = DateTime(2026, 11, 14, 22);

  setUp(() {
    now = DateTime(2026, 11, 14, 22);
    ledger = InMemoryAlarmOccurrenceRepository();
    platform = FakeAlarmPlatform();
    final cancelFuture = CancelFutureOccurrencesUseCase(ledger);
    repository = LedgerAlarmPlatformRepository(
      inner: platform,
      recordScheduled: RecordScheduledOccurrenceUseCase(
        ledger,
        InMemorySettingsAndStreakRepository(),
        cancelFuture,
      ),
      cancelFuture: cancelFuture,
      now: () => now,
    );
  });

  test('real Fajr schedule is recorded in the ledger', () async {
    await repository.scheduleAlarm(
      scheduledAt: DateTime(2026, 11, 15, 5),
      isDryRun: false,
    );

    expect(ledger.all, [fajrAt(DateTime(2026, 11, 15, 5))]);
  });

  test('dry-run schedule is not recorded', () async {
    await repository.scheduleAlarm(
      scheduledAt: DateTime(2026, 11, 14, 22, 1),
      isDryRun: true,
    );

    expect(ledger.all, isEmpty);
  });

  test('platform scheduling failure is not recorded', () async {
    platform.failScheduling = true;

    final result = await repository.scheduleAlarm(
      scheduledAt: DateTime(2026, 11, 15, 5),
      isDryRun: false,
    );

    expect(result.isLeft(), isTrue);
    expect(ledger.all, isEmpty);
  });

  test('cancelling the next Fajr removes the future entry', () async {
    await repository.scheduleAlarm(
      scheduledAt: DateTime(2026, 11, 15, 5),
      isDryRun: false,
    );

    await repository.cancelNextFajrAlarm();

    expect(ledger.all, isEmpty);
  });

  test('cancelling after the alarm was due keeps the entry', () async {
    await repository.scheduleAlarm(
      scheduledAt: DateTime(2026, 11, 15, 5),
      isDryRun: false,
    );
    now = DateTime(2026, 11, 15, 9);

    await repository.cancelNextFajrAlarm();

    expect(ledger.all, hasLength(1));
  });
}
