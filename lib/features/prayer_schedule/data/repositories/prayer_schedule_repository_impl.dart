import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/datasources/prayer_schedule_local_data_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_schedule_day_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config_mapping.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_alarm_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_schedule_repository.dart';
import 'package:fpdart/fpdart.dart';

/// Repository implementation backed by [PrayerScheduleLocalDataSource] and
/// optional [AlarmPlatformRepository] for OS alarm scheduling. The Fajr config
/// the v1.0 screens edit is stored as the shared settings plus the Fajr alarm
/// of [PrayerAlarmRepository].
class PrayerScheduleRepositoryImpl implements PrayerScheduleRepository {
  const PrayerScheduleRepositoryImpl(
    this._localDataSource,
    this._alarmRepository, {
    this._alarmPlatformRepository,
  });

  final PrayerScheduleLocalDataSource _localDataSource;
  final PrayerAlarmRepository _alarmRepository;
  final AlarmPlatformRepository? _alarmPlatformRepository;

  /// What the Fajr config reads as before any location is saved.
  static final FajrAlarmConfig defaultConfig = fajrConfigFrom(
    PrayerCalculationSettings.cairo,
    PrayerAlarm.defaultFor(Prayer.fajr),
  );

  @override
  Future<Either<Failure, List<PrayerSchedule>>> getCached30DaySchedule() async {
    try {
      final models = await _localDataSource.get30DaySchedule();
      return Right(
        models.map((model) => model.toDomain()).toList(growable: false),
      );
    } catch (e) {
      return Left(Failure.cache(message: 'Failed to read 30-day schedule: $e'));
    }
  }

  @override
  Future<Either<Failure, Unit>> save30DaySchedule(
    List<PrayerSchedule> schedules,
  ) async {
    try {
      final models = schedules
          .map(PrayerScheduleDayHiveModel.fromDomain)
          .toList(growable: false);
      await _localDataSource.save30DaySchedule(models);
      return const Right(unit);
    } catch (e) {
      return Left(Failure.cache(message: 'Failed to save 30-day schedule: $e'));
    }
  }

  @override
  Future<Either<Failure, FajrAlarmConfig>> getAlarmConfig() async {
    final settingsResult = await _alarmRepository.getCalculationSettings();
    return settingsResult.fold(Left.new, (settings) async {
      final alarmsResult = await _alarmRepository.getAlarms();
      return alarmsResult.map(
        (alarms) => fajrConfigFrom(settings, _fajrOf(alarms)),
      );
    });
  }

  @override
  Future<Either<Failure, Unit>> saveAlarmConfig(FajrAlarmConfig config) async {
    final alarmsResult = await _alarmRepository.getAlarms();
    return alarmsResult.fold(Left.new, (alarms) async {
      final saveSettings = await _alarmRepository.saveCalculationSettings(
        config.toCalculationSettings(),
      );
      if (saveSettings.isLeft()) {
        return saveSettings;
      }
      return _alarmRepository.saveAlarm(
        config.toFajrAlarm(previous: _fajrOf(alarms)),
      );
    });
  }

  PrayerAlarm _fajrOf(List<PrayerAlarm> alarms) =>
      alarms.firstWhere((PrayerAlarm a) => a.prayer == Prayer.fajr);

  @override
  Future<Either<Failure, DateTime?>> getNextScheduledAlarm() async {
    try {
      final alarm = await _localDataSource.getNextScheduledAlarm();
      return Right(alarm);
    } catch (e) {
      return Left(
        Failure.cache(message: 'Failed to read next scheduled alarm: $e'),
      );
    }
  }

  @override
  Future<Either<Failure, Unit>> saveNextScheduledAlarm(
    DateTime? alarmTime,
  ) async {
    try {
      await _localDataSource.saveNextScheduledAlarm(alarmTime);
    } catch (e) {
      return Left(
        Failure.cache(message: 'Failed to save next scheduled alarm: $e'),
      );
    }

    final AlarmPlatformRepository? platformRepository =
        _alarmPlatformRepository;
    if (platformRepository == null) {
      return const Right(unit);
    }

    if (alarmTime != null) {
      return platformRepository.scheduleAlarm(
        scheduledAt: alarmTime,
        isDryRun: false,
      );
    }
    return platformRepository.cancelNextFajrAlarm();
  }
}
