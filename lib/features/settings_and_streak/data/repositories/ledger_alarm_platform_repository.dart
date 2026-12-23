import 'dart:developer' as developer;

import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../alarm_ringing/domain/entities/alarm_trigger.dart';
import '../../../alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import '../../../prayer_schedule/domain/entities/alarm_strictness.dart';
import '../../../prayer_schedule/domain/entities/prayer.dart';
import '../../../prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import '../../domain/entities/alarm_occurrence.dart';
import '../../domain/usecases/record_scheduled_prayer_results_usecase.dart';
import '../../domain/usecases/record_scheduled_occurrences_usecase.dart';

/// Wraps the platform alarm repository so every successful sync mirrors the
/// window into local records: Fajr into the occurrence ledger that drives the
/// streak, the other prayers into their history. Dry-run alarms and snoozes are
/// forwarded untouched.
class LedgerAlarmPlatformRepository implements AlarmPlatformRepository {
  const LedgerAlarmPlatformRepository({
    required this._inner,
    required this._recordScheduled,
    required this._now,
    this._recordOtherPrayers,
  });

  final AlarmPlatformRepository _inner;
  final RecordScheduledOccurrencesUseCase _recordScheduled;
  final DateTime Function() _now;
  final RecordScheduledPrayerResultsUseCase? _recordOtherPrayers;

  @override
  Future<Either<Failure, Unit>> syncAlarms(
    List<PlannedAlarmOccurrence> alarms,
  ) async {
    final synced = await _inner.syncAlarms(alarms);
    if (synced.isLeft()) {
      return synced;
    }
    final history = await _recordOtherPrayers?.call(
      alarms: alarms,
      now: _now(),
    );
    // The alarms are already scheduled, so a history failure is only logged.
    history?.mapLeft(
      (failure) => developer.log(
        'Prayer history not recorded: ${failure.message}',
        name: 'prayer_history',
      ),
    );
    return _recordScheduled(
      prayerId: fajrPrayerId,
      scheduledTimes: <DateTime>[
        for (final a in alarms)
          if (a.prayer == Prayer.fajr) a.scheduledAt,
      ],
      now: _now(),
    );
  }

  @override
  Future<Either<Failure, Unit>> scheduleDryRunAlarm({
    required DateTime scheduledAt,
  }) => _inner.scheduleDryRunAlarm(scheduledAt: scheduledAt);

  @override
  Future<Either<Failure, Unit>> cancelDryRunAlarm() =>
      _inner.cancelDryRunAlarm();

  @override
  Future<Either<Failure, Unit>> endActiveAlarm({
    required Prayer prayer,
    DateTime? scheduledAt,
    required bool isDryRun,
  }) => _inner.endActiveAlarm(
    prayer: prayer,
    scheduledAt: scheduledAt,
    isDryRun: isDryRun,
  );

  @override
  Future<Either<Failure, Unit>> scheduleSnoozeAlarm({
    required DateTime at,
    required bool isDryRun,
    Prayer prayer = Prayer.fajr,
    DateTime? occurrenceAt,
    AlarmStrictness strictness = AlarmStrictness.strict,
  }) => _inner.scheduleSnoozeAlarm(
    at: at,
    isDryRun: isDryRun,
    prayer: prayer,
    occurrenceAt: occurrenceAt,
    strictness: strictness,
  );

  @override
  Future<Either<Failure, Unit>> cancelAllAlarms() => _inner.cancelAllAlarms();

  @override
  Future<Either<Failure, Unit>> startRinging({
    required bool isDryRun,
    Prayer prayer = Prayer.fajr,
    DateTime? scheduledAt,
    AlarmStrictness strictness = AlarmStrictness.strict,
  }) => _inner.startRinging(
    isDryRun: isDryRun,
    prayer: prayer,
    scheduledAt: scheduledAt,
    strictness: strictness,
  );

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
  Future<Either<Failure, AlarmTrigger?>> consumePendingAlarmTrigger() =>
      _inner.consumePendingAlarmTrigger();

  @override
  void listenForAlarmTriggers(
    void Function(AlarmTrigger trigger)? onTriggered,
  ) => _inner.listenForAlarmTriggers(onTriggered);
}
