import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';
import 'package:fpdart/fpdart.dart';

/// Persistence contract for the six prayer alarms and the calculation
/// settings they share. The first access also migrates the v1.0 Fajr config.
abstract interface class PrayerAlarmRepository {
  /// Returns the stored settings, or Cairo defaults when none were saved.
  Future<Either<Failure, PrayerCalculationSettings>> getCalculationSettings();

  Future<Either<Failure, Unit>> saveCalculationSettings(
    PrayerCalculationSettings settings,
  );

  /// Returns all six alarms in [Prayer] order, using new-install defaults for
  /// any that were never saved.
  Future<Either<Failure, List<PrayerAlarm>>> getAlarms();

  Future<Either<Failure, Unit>> saveAlarm(PrayerAlarm alarm);

  /// Returns, once, the failure that made the v1.0 migration fall back to
  /// defaults, so the caller can show it. Null when nothing went wrong.
  Future<Failure?> takeMigrationFailure();
}
