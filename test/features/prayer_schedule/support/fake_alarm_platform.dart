import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:flutter_test/flutter_test.dart' show Fake;
import 'package:fpdart/fpdart.dart';

/// Records every full alarm set handed to the platform.
class FakeAlarmPlatform extends Fake implements AlarmPlatformRepository {
  final List<List<PlannedAlarmOccurrence>> syncs =
      <List<PlannedAlarmOccurrence>>[];
  Failure? syncFailure;
  bool throwOnce = false;

  List<PlannedAlarmOccurrence> get lastSync => syncs.last;

  @override
  Future<Either<Failure, Unit>> syncAlarms(
    List<PlannedAlarmOccurrence> alarms,
  ) async {
    if (throwOnce) {
      throwOnce = false;
      throw StateError('channel broke');
    }
    syncs.add(alarms);
    final Failure? failure = syncFailure;
    return failure == null ? const Right(unit) : Left(failure);
  }
}
