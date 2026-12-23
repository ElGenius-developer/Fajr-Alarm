import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_schedule_repository.dart';
import 'package:fpdart/fpdart.dart';

/// In-memory [PrayerScheduleRepository] with a fixed Fajr config.
class FakePrayerScheduleRepository implements PrayerScheduleRepository {
  List<PrayerSchedule> cache = <PrayerSchedule>[];
  DateTime? nextAlarm;
  int savedSchedules = 0;
  FajrAlarmConfig config = const FajrAlarmConfig(
    latitude: 30.0444,
    longitude: 31.2357,
  );

  @override
  Future<Either<Failure, List<PrayerSchedule>>>
  getCached30DaySchedule() async => Right(cache);

  @override
  Future<Either<Failure, Unit>> save30DaySchedule(
    List<PrayerSchedule> schedules,
  ) async {
    cache = schedules;
    savedSchedules++;
    return const Right(unit);
  }

  @override
  Future<Either<Failure, DateTime?>> getNextScheduledAlarm() async =>
      Right(nextAlarm);

  @override
  Future<Either<Failure, Unit>> saveNextScheduledAlarm(
    DateTime? alarmTime,
  ) async {
    nextAlarm = alarmTime;
    return const Right(unit);
  }

  @override
  Future<Either<Failure, FajrAlarmConfig>> getAlarmConfig() async =>
      Right(config);

  @override
  Future<Either<Failure, Unit>> saveAlarmConfig(FajrAlarmConfig config) async =>
      throw UnimplementedError();
}
