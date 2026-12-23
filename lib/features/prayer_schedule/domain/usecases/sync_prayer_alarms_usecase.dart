import 'dart:async';

import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_alarm_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_schedule_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/settings_and_streak_repository.dart';
import 'package:fpdart/fpdart.dart';

/// What [SyncPrayerAlarmsUseCase] put on the platform.
class AlarmSyncResult {
  const AlarmSyncResult({required this.occurrences, required this.nextFajr});

  final List<PlannedAlarmOccurrence> occurrences;

  /// First Fajr occurrence, or null when Fajr is off or on vacation for the
  /// whole window. This is what the screen and the lock window use.
  final DateTime? nextFajr;
}

/// Makes the platform hold the next seven days of every enabled prayer alarm.
///
/// Called on app start and resume and after every alarm, settings, location
/// or vacation change. It always sends the full desired set; native code
/// diffs, so calling it often is cheap and calling it twice is harmless.
class SyncPrayerAlarmsUseCase {
  SyncPrayerAlarmsUseCase({
    required this._alarms,
    required this._schedule,
    required this._settings,
    required this._platform,
    required this._calculate30DaySchedule,
    this._plan = const PlanAlarmOccurrencesUseCase(),
    this._isSetupComplete,
  });

  final PrayerAlarmRepository _alarms;
  final PrayerScheduleRepository _schedule;
  final SettingsAndStreakRepository _settings;
  final AlarmPlatformRepository _platform;
  final Calculate30DayScheduleUseCase _calculate30DaySchedule;
  final PlanAlarmOccurrencesUseCase _plan;

  /// Until onboarding is done there is no chosen location, so nothing may be
  /// scheduled.
  final Future<bool> Function()? _isSetupComplete;

  Future<void> _queue = Future<void>.value();

  /// Runs one sync after any sync already in flight, so two quick calls never
  /// interleave their reads and writes.
  Future<Either<Failure, AlarmSyncResult>> call({DateTime? now}) {
    final Completer<Either<Failure, AlarmSyncResult>> done =
        Completer<Either<Failure, AlarmSyncResult>>();
    _queue = _queue.then((_) async {
      try {
        done.complete(await _sync(now ?? DateTime.now()));
      } catch (error) {
        done.complete(
          Left(Failure.unexpected(message: 'Alarm sync failed: $error')),
        );
      }
    });
    return done.future;
  }

  Future<Either<Failure, AlarmSyncResult>> _sync(DateTime now) async {
    final Future<bool> Function()? isSetupComplete = _isSetupComplete;
    if (isSetupComplete != null && !await isSetupComplete()) {
      return const Right(_empty);
    }
    final alarmsResult = await _alarms.getAlarms();
    if (alarmsResult.isLeft()) {
      return alarmsResult.map((_) => _empty);
    }
    final List<PrayerAlarm> alarms = alarmsResult.getOrElse((_) => const []);

    final settingsResult = await _settings.getSettings();
    if (settingsResult.isLeft()) {
      return settingsResult.map((_) => _empty);
    }
    final vacation = settingsResult.toNullable()?.vacationMode;

    final DateTime start = PlanAlarmOccurrencesUseCase.windowStart(
      now: now,
      vacation: vacation,
    );
    final schedulesResult = await _schedulesFor(alarms, start, now);
    if (schedulesResult.isLeft()) {
      return schedulesResult.map((_) => _empty);
    }

    final planResult = _plan(
      alarms: alarms,
      schedules: schedulesResult.getOrElse((_) => const []),
      vacation: vacation,
      now: now,
    );
    if (planResult.isLeft()) {
      return planResult.map((_) => _empty);
    }
    final List<PlannedAlarmOccurrence> planned = planResult.getOrElse(
      (_) => const [],
    );

    final DateTime? nextFajr = planned
        .where((PlannedAlarmOccurrence o) => o.prayer == Prayer.fajr)
        .map((PlannedAlarmOccurrence o) => o.scheduledAt)
        .firstOrNull;
    final saved = await _schedule.saveNextScheduledAlarm(nextFajr);
    final synced = await _platform.syncAlarms(planned);

    final Failure? failure = synced.fold(
      (Failure f) => f,
      (_) => saved.fold((Failure f) => f, (_) => null),
    );
    if (failure != null) {
      return Left(failure);
    }
    return Right(AlarmSyncResult(occurrences: planned, nextFajr: nextFajr));
  }

  /// Always calculated from the current settings: the cache does not record
  /// which location it was built for. It is refreshed on the way, and a failed
  /// cache write never blocks scheduling.
  Future<Either<Failure, List<PrayerSchedule>>> _schedulesFor(
    List<PrayerAlarm> alarms,
    DateTime start,
    DateTime now,
  ) async {
    final List<PrayerAlarm> enabled = alarms
        .where((PrayerAlarm a) => a.isEnabled)
        .toList();
    if (enabled.isEmpty) {
      return const Right(<PrayerSchedule>[]);
    }
    final settingsResult = await _alarms.getCalculationSettings();
    return settingsResult.fold(Left.new, (
      PrayerCalculationSettings settings,
    ) async {
      await _calculate30DaySchedule(settings: settings, startDate: now);
      final List<DateTime> required = PlanAlarmOccurrencesUseCase.requiredDays(
        alarms: enabled,
        start: start,
      );
      return _calculate30DaySchedule(
        settings: settings,
        startDate: required.first,
        days: required.length,
        persist: false,
      );
    });
  }

  static const AlarmSyncResult _empty = AlarmSyncResult(
    occurrences: <PlannedAlarmOccurrence>[],
    nextFajr: null,
  );
}
