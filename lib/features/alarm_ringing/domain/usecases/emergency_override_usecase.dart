import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_state_entity.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_status.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/end_alarm_group.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/resolve_merged_alarm_usecase.dart';
import 'package:fpdart/fpdart.dart';

/// Handles Touch-Mute + 60s continuous hold Emergency Override (FR-6.2).
class EmergencyOverrideUseCase {
  const EmergencyOverrideUseCase(
    this._platformRepository, {
    this._now = DateTime.now,
    this._group,
  });

  final AlarmPlatformRepository _platformRepository;
  final ResolveMergedAlarmUseCase? _group;
  final DateTime Function() _now;

  /// Immediately mutes ringing audio on finger down if monthly quota remains.
  Future<Either<Failure, Unit>> beginTouchMute({
    required int remainingEmergencyOverrides,
  }) async {
    if (remainingEmergencyOverrides <= 0) {
      return left(
        const Failure.quotaExceeded(
          message: 'No emergency overrides remaining this month.',
        ),
      );
    }
    return _platformRepository.muteRingingAudio();
  }

  /// Unmutes ringing audio when the user releases the button before 60s.
  Future<Either<Failure, Unit>> cancelEarlyRelease() {
    return _platformRepository.unmuteRingingAudio();
  }

  /// Completes emergency override after 60s continuous hold.
  Future<Either<Failure, AlarmStateEntity>> completeOverride(
    AlarmStateEntity currentState,
  ) async {
    if (currentState.remainingEmergencyOverrides <= 0) {
      return left(
        const Failure.quotaExceeded(
          message: 'No emergency overrides remaining this month.',
        ),
      );
    }

    final stopResult = await _platformRepository.stopRinging();
    if (stopResult.isLeft()) {
      return stopResult.map((_) => currentState);
    }

    await _platformRepository.disableScreenPinning();
    final AlarmStateEntity ringing = await _withGroup(currentState);
    await endAlarmGroup(_platformRepository, ringing, now: _now());

    final nextQuota = currentState.isDryRun
        ? currentState.remainingEmergencyOverrides
        : currentState.remainingEmergencyOverrides - 1;

    return right(
      ringing.copyWith(
        status: AlarmStatus.completed,
        remainingEmergencyOverrides: nextQuota,
      ),
    );
  }

  /// Native code can merge alarms the screen never heard of, and ending without
  /// them would leave them with no outcome.
  Future<AlarmStateEntity> _withGroup(AlarmStateEntity state) async {
    final DateTime? scheduledAt = state.scheduledAt;
    final ResolveMergedAlarmUseCase? group = _group;
    if (group == null || scheduledAt == null || state.isDryRun) return state;
    final List<DueOccurrence> others = await group.othersRingingWith(
      DueOccurrence(
        prayer: state.prayer,
        scheduledAt: scheduledAt,
        strictness: state.strictness,
      ),
    );
    return state.copyWith(
      merged: <DueOccurrence>[
        ...state.merged,
        for (final DueOccurrence o in others)
          if (!state.merged.any(o.isSameOccurrence)) o,
      ],
    );
  }
}
