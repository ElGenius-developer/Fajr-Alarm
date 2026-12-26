import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_state_entity.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_status.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/end_alarm_group.dart';
import 'package:fpdart/fpdart.dart';

/// Stops ringing, disables screen pinning, ends only the occurrences that rang
/// (their cascades and snooze), and marks completed.
class CompleteAlarmUseCase {
  const CompleteAlarmUseCase(
    this._platformRepository, {
    this._now = DateTime.now,
  });

  final AlarmPlatformRepository _platformRepository;
  final DateTime Function() _now;

  Future<Either<Failure, AlarmStateEntity>> call(
    AlarmStateEntity currentState,
  ) async {
    final stopResult = await _platformRepository.stopRinging();
    if (stopResult.isLeft()) {
      return stopResult.map((_) => currentState);
    }

    await _platformRepository.disableScreenPinning();
    await endAlarmGroup(_platformRepository, currentState, now: _now());

    return right(currentState.copyWith(status: AlarmStatus.completed));
  }
}
