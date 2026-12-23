import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_alarm_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_schedule_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/is_within_pre_fajr_lock_window_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/load_prayer_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/vacation_mode_config.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/settings_and_streak_repository.dart';
import 'package:fpdart/fpdart.dart';

/// Everything the home screen needs about the six alarms.
class PrayerAlarmsBoard {
  const PrayerAlarmsBoard({
    required this.alarms,
    required this.schedules,
    required this.isFajrLocked,
    this.vacation,
    this.warning,
  });

  final List<PrayerAlarm> alarms;

  /// From yesterday until a week past the end of any vacation.
  final List<PrayerSchedule> schedules;
  final bool isFajrLocked;
  final VacationModeConfig? vacation;

  /// A scheduling or migration problem found while loading.
  final Failure? warning;
}

class LoadPrayerAlarmsBoardUseCase {
  const LoadPrayerAlarmsBoardUseCase({
    required this._loadSchedule,
    required this._alarms,
    required this._schedule,
    required this._settings,
    required this._calculate30DaySchedule,
    this._isWithinLockWindow = const IsWithinPreFajrLockWindowUseCase(),
  });

  static const int _spareDays = 3;

  final LoadPrayerScheduleUseCase _loadSchedule;
  final PrayerAlarmRepository _alarms;
  final PrayerScheduleRepository _schedule;
  final SettingsAndStreakRepository _settings;
  final Calculate30DayScheduleUseCase _calculate30DaySchedule;
  final IsWithinPreFajrLockWindowUseCase _isWithinLockWindow;

  /// With [sync] the platform alarms are brought up to date as well; without
  /// it the board is only read back.
  Future<Either<Failure, PrayerAlarmsBoard>> call({
    required DateTime now,
    bool sync = true,
  }) async {
    Failure? warning;
    bool isLocked;
    if (sync) {
      final loaded = await _loadSchedule(now: now);
      if (loaded.isLeft()) {
        return Left(loaded.getLeft().toNullable()!);
      }
      final PrayerScheduleOverview overview = loaded.toNullable()!;
      warning = overview.actionFailure;
      isLocked = overview.isWithinLockWindow;
    } else {
      final next = await _schedule.getNextScheduledAlarm();
      isLocked = _isWithinLockWindow(
        alarmTime: next.getOrElse((_) => null),
        now: now,
      ).getOrElse((_) => false);
    }

    final alarms = await _alarms.getAlarms();
    if (alarms.isLeft()) {
      return Left(alarms.getLeft().toNullable()!);
    }
    final settings = await _settings.getSettings();
    if (settings.isLeft()) {
      return Left(settings.getLeft().toNullable()!);
    }
    final VacationModeConfig? vacation = settings.toNullable()?.vacationMode;
    final calculation = await _alarms.getCalculationSettings();
    if (calculation.isLeft()) {
      return Left(calculation.getLeft().toNullable()!);
    }

    final DateTime yesterday = DateTime(now.year, now.month, now.day - 1);
    final DateTime start = PlanAlarmOccurrencesUseCase.windowStart(
      now: now,
      vacation: vacation,
    );
    final schedules = await _calculate30DaySchedule(
      settings: calculation.toNullable()!,
      startDate: yesterday,
      days:
          start.difference(yesterday).inDays +
          PlanAlarmOccurrencesUseCase.windowDays +
          _spareDays,
      persist: false,
    );
    return schedules.map(
      (List<PrayerSchedule> days) => PrayerAlarmsBoard(
        alarms: alarms.toNullable()!,
        schedules: days,
        isFajrLocked: isLocked,
        vacation: vacation,
        warning: warning,
      ),
    );
  }
}
