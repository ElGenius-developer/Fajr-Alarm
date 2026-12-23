import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/prayer_active_alarm_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config_mapping.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_schedule_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/get_next_fajr_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/is_within_pre_fajr_lock_window_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/load_prayer_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/sync_prayer_alarms_usecase.dart';
import 'package:fpdart/fpdart.dart';

/// Updates [FajrAlarmConfig], recalculates the 30-day rolling schedule,
/// and enforces the Pre-Fajr Lock Window (FR-5.4).
class UpdateFajrAlarmConfigUseCase {
  const UpdateFajrAlarmConfigUseCase({
    required this._repository,
    required this._calculate30DaySchedule,
    required this._getNextFajrAlarm,
    required this._isWithinLockWindow,
    this._syncAlarms,
    this._activeAlarms,
  });

  final PrayerScheduleRepository _repository;
  final Calculate30DayScheduleUseCase _calculate30DaySchedule;
  final GetNextFajrAlarmUseCase _getNextFajrAlarm;
  final IsWithinPreFajrLockWindowUseCase _isWithinLockWindow;
  final SyncPrayerAlarmsUseCase? _syncAlarms;
  final PrayerActiveAlarmRepository? _activeAlarms;

  Future<Either<Failure, PrayerScheduleOverview>> call({
    required FajrAlarmConfig newConfig,
    DateTime? now,
    bool isChallengePending = false,
  }) async {
    final effectiveNow = now ?? DateTime.now();

    final active = (await _activeAlarms?.readFor(Prayer.fajr))
        ?.getOrElse((_) => null);
    if (active != null && active.locks(Prayer.fajr)) {
      return const Left(
        Failure.alarmActive(
          message: 'This alarm cannot be changed while it rings or is snoozed.',
        ),
      );
    }

    final currentAlarmResult = await _repository.getNextScheduledAlarm();
    final currentAlarm = currentAlarmResult.getOrElse((_) => null);

    final lockResult = _isWithinLockWindow(
      alarmTime: currentAlarm,
      now: effectiveNow,
      isChallengePending: isChallengePending,
    );

    final isLocked = lockResult.getOrElse((_) => false);
    if (isLocked) {
      return const Left(
        Failure.lockWindow(
          message: 'Cannot modify alarm during Pre-Fajr Lock Window (T - 30m).',
        ),
      );
    }

    final saveConfigResult = await _repository.saveAlarmConfig(newConfig);
    if (saveConfigResult.isLeft()) {
      return saveConfigResult.fold(
        Left.new,
        (_) => const Left(Failure.unexpected(message: 'Unexpected error')),
      );
    }

    final calcResult = await _calculate30DaySchedule(
      settings: newConfig.toCalculationSettings(),
      startDate: effectiveNow,
    );

    return calcResult.fold(Left.new, (schedules) async {
      final nextAlarmResult = _getNextFajrAlarm(
        schedules: schedules,
        config: newConfig,
        now: effectiveNow,
      );
      return nextAlarmResult.fold(Left.new, (computedNext) async {
        final saveNextResult = await _repository.saveNextScheduledAlarm(
          computedNext,
        );
        Failure? schedulingFailure = saveNextResult.fold(
          (Failure failure) => failure,
          (_) => null,
        );
        DateTime? nextAlarm = computedNext;
        final synced = await _syncAlarms?.call(now: effectiveNow);
        synced?.fold(
          (Failure failure) => schedulingFailure ??= failure,
          (AlarmSyncResult result) => nextAlarm = result.nextFajr,
        );
        final updatedLock = _isWithinLockWindow(
          alarmTime: nextAlarm,
          now: effectiveNow,
          isChallengePending: isChallengePending,
        ).getOrElse((_) => false);

        return Right(
          PrayerScheduleOverview(
            config: newConfig,
            schedules: schedules,
            nextAlarmTime: nextAlarm,
            isWithinLockWindow: updatedLock,
            actionFailure: schedulingFailure,
          ),
        );
      });
    });
  }
}
