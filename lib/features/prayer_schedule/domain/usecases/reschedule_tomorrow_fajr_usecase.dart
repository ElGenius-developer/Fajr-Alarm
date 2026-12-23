import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config_mapping.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_schedule_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/get_next_fajr_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/sync_prayer_alarms_usecase.dart';
import 'package:fpdart/fpdart.dart';

/// Reschedules the next alarms once the current alarm transitions to
/// `[COMPLETED]` (FR-1.3), refreshing the 30-day rolling cache if needed and
/// re-syncing every prayer's native alarms. Also used after vacation changes.
class RescheduleTomorrowFajrUseCase {
  const RescheduleTomorrowFajrUseCase({
    required this._repository,
    required this._calculate30DaySchedule,
    required this._getNextFajrAlarm,
    this._syncAlarms,
  });

  final PrayerScheduleRepository _repository;
  final Calculate30DayScheduleUseCase _calculate30DaySchedule;
  final GetNextFajrAlarmUseCase _getNextFajrAlarm;
  final SyncPrayerAlarmsUseCase? _syncAlarms;

  /// Computes and persists the next Fajr alarm after [completedAt].
  Future<Either<Failure, DateTime?>> call({DateTime? completedAt}) async {
    final effectiveCompletedAt = completedAt ?? DateTime.now();

    final configResult = await _repository.getAlarmConfig();
    return configResult.fold(Left.new, (config) async {
      final schedulesResult = await _repository.getCached30DaySchedule();
      var schedules = schedulesResult.getOrElse((_) => const []);

      final hasUpcoming = schedules.any(
        (s) => s.fajrTime.isAfter(effectiveCompletedAt),
      );

      if (schedulesResult.isLeft() || schedules.length < 2 || !hasUpcoming) {
        final recalcResult = await _calculate30DaySchedule(
          settings: config.toCalculationSettings(),
          startDate: effectiveCompletedAt,
        );
        if (recalcResult.isLeft()) {
          return recalcResult.fold(
            Left.new,
            (_) => const Left(Failure.unexpected(message: 'Unexpected error')),
          );
        }
        schedules = recalcResult.getOrElse((_) => const []);
      }

      final nextAlarmResult = _getNextFajrAlarm(
        schedules: schedules,
        config: config,
        now: effectiveCompletedAt,
      );

      return nextAlarmResult.fold(Left.new, (nextAlarm) async {
        final saveResult = await _repository.saveNextScheduledAlarm(nextAlarm);
        if (saveResult.isLeft()) {
          return saveResult.map((_) => nextAlarm);
        }
        final synced = await _syncAlarms?.call(now: effectiveCompletedAt);
        if (synced == null) {
          return Right(nextAlarm);
        }
        return synced.map((AlarmSyncResult result) => result.nextFajr);
      });
    });
  }
}
