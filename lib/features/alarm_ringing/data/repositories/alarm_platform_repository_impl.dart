import 'package:flutter/services.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../prayer_schedule/domain/entities/alarm_strictness.dart';
import '../../../prayer_schedule/domain/entities/prayer.dart';
import '../../../prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import '../../domain/entities/alarm_trigger.dart';
import '../../domain/repositories/alarm_platform_repository.dart';
import '../models/alarm_trigger_payload.dart';
import '../datasources/alarm_platform_data_source.dart';

/// Repository implementation delegating alarm platform operations to [AlarmPlatformDataSource].
class AlarmPlatformRepositoryImpl implements AlarmPlatformRepository {
  AlarmPlatformRepositoryImpl({required this.dataSource});

  final AlarmPlatformDataSource dataSource;

  @override
  Future<Either<Failure, Unit>> syncAlarms(
    List<PlannedAlarmOccurrence> alarms,
  ) => _guard(() async {
    await dataSource.syncAlarms(alarms);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> scheduleDryRunAlarm({
    required DateTime scheduledAt,
  }) => _guard(() async {
    await dataSource.scheduleDryRunAlarm(scheduledAt: scheduledAt);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> cancelDryRunAlarm() => _guard(() async {
    await dataSource.cancelDryRunAlarm();
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> endActiveAlarm({
    required Prayer prayer,
    DateTime? scheduledAt,
    required bool isDryRun,
  }) => _guard(() async {
    await dataSource.endActiveAlarm(
      prayer: prayer,
      scheduledAt: scheduledAt,
      isDryRun: isDryRun,
    );
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> scheduleSnoozeAlarm({
    required DateTime at,
    required bool isDryRun,
    Prayer prayer = Prayer.fajr,
    DateTime? occurrenceAt,
    AlarmStrictness strictness = AlarmStrictness.strict,
  }) => _guard(() async {
    await dataSource.scheduleSnoozeAlarm(
      at: at,
      isDryRun: isDryRun,
      prayer: prayer,
      occurrenceAt: occurrenceAt,
      strictness: strictness,
    );
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> cancelAllAlarms() => _guard(() async {
    await dataSource.cancelAllAlarms();
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> startRinging({
    required bool isDryRun,
    Prayer prayer = Prayer.fajr,
    DateTime? scheduledAt,
    AlarmStrictness strictness = AlarmStrictness.strict,
  }) => _guard(() async {
    await dataSource.startRinging(
      isDryRun: isDryRun,
      prayer: prayer,
      scheduledAt: scheduledAt,
      strictness: strictness,
    );
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> stopRinging() => _guard(() async {
    await dataSource.stopRinging();
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> muteRingingAudio() => _guard(() async {
    await dataSource.muteRingingAudio();
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> unmuteRingingAudio() => _guard(() async {
    await dataSource.unmuteRingingAudio();
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> enableScreenPinning() => _guard(() async {
    await dataSource.enableScreenPinning();
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> disableScreenPinning() => _guard(() async {
    await dataSource.disableScreenPinning();
    return unit;
  });

  @override
  Future<Either<Failure, bool>> canUseFullScreenIntent() =>
      _guard(dataSource.canUseFullScreenIntent);

  @override
  Future<Either<Failure, Unit>> requestFullScreenIntentPermission() =>
      _guard(() async {
        await dataSource.requestFullScreenIntentPermission();
        return unit;
      });

  @override
  Future<Either<Failure, bool>> isIgnoringBatteryOptimizations() =>
      _guard(dataSource.isIgnoringBatteryOptimizations);

  @override
  Future<Either<Failure, Unit>> requestIgnoreBatteryOptimizations() =>
      _guard(() async {
        await dataSource.requestIgnoreBatteryOptimizations();
        return unit;
      });

  @override
  Future<Either<Failure, AlarmTrigger?>> consumePendingAlarmTrigger() =>
      _guard(() async {
        final Map<Object?, Object?>? payload = await dataSource
            .consumePendingAlarmTrigger();
        return payload == null ? null : parseAlarmTrigger(payload);
      });

  @override
  void listenForAlarmTriggers(
    void Function(AlarmTrigger trigger)? onTriggered,
  ) {
    dataSource.setAlarmTriggeredHandler(
      onTriggered == null
          ? null
          : (Map<Object?, Object?> payload) =>
                onTriggered(parseAlarmTrigger(payload)),
    );
  }

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Right(await action());
    } on PlatformException catch (error) {
      final message = error.message ?? error.code;
      if (error.code == 'PERMISSION_DENIED') {
        return Left(Failure.permission(message: message));
      }
      if (error.code == 'MAXIMUM_LIMIT_REACHED') {
        return Left(Failure.alarmLimitReached(message: message));
      }
      return Left(Failure.platform(message: message));
    } on MissingPluginException catch (error) {
      return Left(
        Failure.platform(
          message: error.message ?? 'Alarm platform channel not registered',
        ),
      );
    } catch (_) {
      return const Left(
        Failure.unexpected(message: 'Unexpected alarm platform failure'),
      );
    }
  }
}
