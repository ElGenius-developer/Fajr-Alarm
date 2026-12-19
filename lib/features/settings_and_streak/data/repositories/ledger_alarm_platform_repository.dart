import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import '../../domain/entities/alarm_occurrence.dart';
import '../../domain/usecases/cancel_future_occurrences_usecase.dart';
import '../../domain/usecases/record_scheduled_occurrence_usecase.dart';

/// Wraps the platform alarm repository handed to the prayer schedule so every
/// real Fajr schedule or cancel is mirrored into the occurrence ledger.
///
/// Dry-run alarms and snoozes are forwarded untouched.
class LedgerAlarmPlatformRepository implements AlarmPlatformRepository {
  const LedgerAlarmPlatformRepository({
    required this._inner,
    required this._recordScheduled,
    required this._cancelFuture,
    required this._now,
  });

  final AlarmPlatformRepository _inner;
  final RecordScheduledOccurrenceUseCase _recordScheduled;
  final CancelFutureOccurrencesUseCase _cancelFuture;
  final DateTime Function() _now;

  @override
  Future<Either<Failure, Unit>> scheduleAlarm({
    required DateTime scheduledAt,
    required bool isDryRun,
  }) async {
    final scheduled = await _inner.scheduleAlarm(
      scheduledAt: scheduledAt,
      isDryRun: isDryRun,
    );
    if (scheduled.isLeft() || isDryRun) {
      return scheduled;
    }
    return _recordScheduled(
      prayerId: fajrPrayerId,
      scheduledAt: scheduledAt,
      isDryRun: false,
      now: _now(),
    );
  }

  @override
  Future<Either<Failure, Unit>> cancelNextFajrAlarm() async {
    final cancelled = await _inner.cancelNextFajrAlarm();
    if (cancelled.isLeft()) {
      return cancelled;
    }
    return _cancelFuture(prayerId: fajrPrayerId, now: _now());
  }

  @override
  Future<Either<Failure, Unit>> scheduleSnoozeAlarm({
    required DateTime at,
    required bool isDryRun,
  }) => _inner.scheduleSnoozeAlarm(at: at, isDryRun: isDryRun);

  @override
  Future<Either<Failure, Unit>> cancelAllAlarms() => _inner.cancelAllAlarms();

  @override
  Future<Either<Failure, Unit>> startRinging({required bool isDryRun}) =>
      _inner.startRinging(isDryRun: isDryRun);

  @override
  Future<Either<Failure, Unit>> stopRinging() => _inner.stopRinging();

  @override
  Future<Either<Failure, Unit>> muteRingingAudio() => _inner.muteRingingAudio();

  @override
  Future<Either<Failure, Unit>> unmuteRingingAudio() =>
      _inner.unmuteRingingAudio();

  @override
  Future<Either<Failure, Unit>> enableScreenPinning() =>
      _inner.enableScreenPinning();

  @override
  Future<Either<Failure, Unit>> disableScreenPinning() =>
      _inner.disableScreenPinning();

  @override
  Future<Either<Failure, bool>> canUseFullScreenIntent() =>
      _inner.canUseFullScreenIntent();

  @override
  Future<Either<Failure, Unit>> requestFullScreenIntentPermission() =>
      _inner.requestFullScreenIntentPermission();

  @override
  Future<Either<Failure, bool>> isIgnoringBatteryOptimizations() =>
      _inner.isIgnoringBatteryOptimizations();

  @override
  Future<Either<Failure, Unit>> requestIgnoreBatteryOptimizations() =>
      _inner.requestIgnoreBatteryOptimizations();

  @override
  Future<Either<Failure, Map<String, dynamic>?>> consumePendingAlarmTrigger() =>
      _inner.consumePendingAlarmTrigger();

  @override
  void listenForAlarmTriggers(
    void Function({required bool isDryRun, required bool snoozeUsed})?
    onTriggered,
  ) => _inner.listenForAlarmTriggers(onTriggered);
}
