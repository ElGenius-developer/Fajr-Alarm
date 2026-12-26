import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter_test/flutter_test.dart' show Fake;
import 'package:fpdart/fpdart.dart';

import 'merged_fakes.dart';

/// Records what the app asks the platform to do while alarms ring and end.
/// Ending an alarm also drops it from [merged], as native code does.
class RecordingPlatform extends Fake implements AlarmPlatformRepository {
  RecordingPlatform([this.merged]);

  final FakeMergedAlarms? merged;
  final List<Prayer> ended = <Prayer>[];
  final List<Prayer> rung = <Prayer>[];
  final List<AlarmTrigger> pending = <AlarmTrigger>[];
  int stops = 0;

  Future<Either<Failure, Unit>> _ok() async => const Right(unit);

  @override
  Future<Either<Failure, Unit>> stopRinging() {
    stops++;
    return _ok();
  }

  @override
  Future<Either<Failure, Unit>> disableScreenPinning() => _ok();

  @override
  Future<Either<Failure, Unit>> enableScreenPinning() => _ok();

  @override
  Future<Either<Failure, Unit>> endActiveAlarm({
    required Prayer prayer,
    DateTime? scheduledAt,
    required bool isDryRun,
  }) {
    ended.add(prayer);
    merged?.end(prayer);
    return _ok();
  }

  @override
  Future<Either<Failure, Unit>> startRinging({
    required bool isDryRun,
    Prayer prayer = Prayer.fajr,
    DateTime? scheduledAt,
    AlarmStrictness strictness = AlarmStrictness.strict,
  }) {
    rung.add(prayer);
    return _ok();
  }

  @override
  Future<Either<Failure, AlarmTrigger?>> consumePendingAlarmTrigger() async =>
      Right(pending.isEmpty ? null : pending.removeAt(0));

  @override
  Future<Either<Failure, Unit>> muteRingingAudio() => _ok();

  @override
  Future<Either<Failure, Unit>> unmuteRingingAudio() => _ok();

  @override
  Future<Either<Failure, Unit>> scheduleSnoozeAlarm({
    required DateTime at,
    required bool isDryRun,
    Prayer prayer = Prayer.fajr,
    DateTime? occurrenceAt,
    AlarmStrictness strictness = AlarmStrictness.strict,
  }) => _ok();
}
