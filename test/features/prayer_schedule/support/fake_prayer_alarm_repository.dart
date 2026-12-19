import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_alarm_repository.dart';
import 'package:fpdart/fpdart.dart';

/// In-memory [PrayerAlarmRepository] holding new-install defaults until written.
class FakePrayerAlarmRepository implements PrayerAlarmRepository {
  PrayerCalculationSettings settings = PrayerCalculationSettings.cairo;
  final Map<Prayer, PrayerAlarm> alarms = <Prayer, PrayerAlarm>{
    for (final Prayer p in Prayer.values) p: PrayerAlarm.defaultFor(p),
  };
  Failure? failure;
  Failure? pendingMigrationFailure;

  @override
  Future<Either<Failure, PrayerCalculationSettings>>
  getCalculationSettings() async =>
      failure == null ? Right(settings) : Left(failure!);

  @override
  Future<Either<Failure, Unit>> saveCalculationSettings(
    PrayerCalculationSettings value,
  ) async {
    if (failure != null) return Left(failure!);
    settings = value;
    return const Right(unit);
  }

  @override
  Future<Either<Failure, List<PrayerAlarm>>> getAlarms() async =>
      failure == null
      ? Right(<PrayerAlarm>[for (final Prayer p in Prayer.values) alarms[p]!])
      : Left(failure!);

  @override
  Future<Either<Failure, Unit>> saveAlarm(PrayerAlarm alarm) async {
    if (failure != null) return Left(failure!);
    alarms[alarm.prayer] = alarm;
    return const Right(unit);
  }

  @override
  Future<Failure?> takeMigrationFailure() async {
    final Failure? taken = pendingMigrationFailure;
    pendingMigrationFailure = null;
    return taken;
  }
}
