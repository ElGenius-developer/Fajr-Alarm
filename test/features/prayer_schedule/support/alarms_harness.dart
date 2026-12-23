import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/get_next_fajr_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/is_within_pre_fajr_lock_window_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/load_prayer_alarms_board_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/load_prayer_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/update_fajr_alarm_config_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/update_prayer_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/user_settings.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/settings_and_streak_repository.dart';
import 'package:flutter_test/flutter_test.dart' show Fake;
import 'package:fpdart/fpdart.dart';

import 'fake_prayer_alarm_repository.dart';
import 'fake_prayer_schedule_repository.dart';

class FakeSettingsRepository extends Fake
    implements SettingsAndStreakRepository {
  UserSettings settings = const UserSettings();

  @override
  Future<Either<Failure, UserSettings>> getSettings() async => Right(settings);
}

/// Counts saves and can fail them.
class RecordingAlarmRepository extends FakePrayerAlarmRepository {
  final List<PrayerAlarm> saved = <PrayerAlarm>[];
  Failure? saveFailure;

  @override
  Future<Either<Failure, Unit>> saveAlarm(PrayerAlarm alarm) async {
    final Failure? failure = saveFailure;
    if (failure != null) return Left(failure);
    saved.add(alarm);
    return super.saveAlarm(alarm);
  }
}

class _ScheduleRepository extends FakePrayerScheduleRepository {
  @override
  Future<Either<Failure, Unit>> saveAlarmConfig(value) async {
    config = value;
    return const Right(unit);
  }
}

/// The real use cases over in-memory repositories.
class AlarmsHarness {
  AlarmsHarness({DateTime? now}) : now = now ?? DateTime(2026, 5, 2, 12);

  DateTime now;
  final RecordingAlarmRepository alarms = RecordingAlarmRepository();
  final FakePrayerScheduleRepository schedule = _ScheduleRepository();
  final FakeSettingsRepository settings = FakeSettingsRepository();

  /// Adhan of [prayer] on the day of [now], in the machine's time zone.
  Future<DateTime> adhan(Prayer prayer) async {
    final days = await Calculate30DayScheduleUseCase(schedule)(
      settings: alarms.settings,
      startDate: now,
      days: 1,
      persist: false,
    );
    return days.getOrElse((f) => throw StateError('$f')).first.adhanOf(prayer)!;
  }

  LoadPrayerAlarmsBoardUseCase get loadBoard {
    final calculate = Calculate30DayScheduleUseCase(schedule);
    return LoadPrayerAlarmsBoardUseCase(
      loadSchedule: LoadPrayerScheduleUseCase(
        repository: schedule,
        calculate30DaySchedule: calculate,
        getNextFajrAlarm: const GetNextFajrAlarmUseCase(),
        isWithinLockWindow: const IsWithinPreFajrLockWindowUseCase(),
        alarms: alarms,
      ),
      alarms: alarms,
      schedule: schedule,
      settings: settings,
      calculate30DaySchedule: calculate,
    );
  }

  PrayerAlarmsCubit cubit() => PrayerAlarmsCubit(
    loadBoard: loadBoard,
    updateAlarm: UpdatePrayerAlarmUseCase(
      alarms: alarms,
      updateFajr: UpdateFajrAlarmConfigUseCase(
        repository: schedule,
        calculate30DaySchedule: Calculate30DayScheduleUseCase(schedule),
        getNextFajrAlarm: const GetNextFajrAlarmUseCase(),
        isWithinLockWindow: const IsWithinPreFajrLockWindowUseCase(),
      ),
    ),
    now: () => now,
  );
}
