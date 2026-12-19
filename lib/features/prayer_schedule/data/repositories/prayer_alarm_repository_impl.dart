import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/datasources/prayer_alarm_local_data_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/migration/prayer_alarm_migrator.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_alarm_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_calculation_settings_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_alarm_repository.dart';
import 'package:fpdart/fpdart.dart';

/// [PrayerAlarmRepository] backed by Hive. Every call first makes sure the
/// v1.0 migration has finished, so nothing reads or writes before it.
class PrayerAlarmRepositoryImpl implements PrayerAlarmRepository {
  PrayerAlarmRepositoryImpl(this._dataSource, this._migrator);

  final PrayerAlarmLocalDataSource _dataSource;
  final PrayerAlarmMigrator _migrator;

  bool _isMigrated = false;
  Future<Either<Failure, Unit>>? _migrationInFlight;
  Failure? _migrationFailure;

  Future<Either<Failure, Unit>> _ensureMigrated() {
    if (_isMigrated) {
      return Future.value(const Right(unit));
    }
    return _migrationInFlight ??= _runMigration().whenComplete(() {
      _migrationInFlight = null;
    });
  }

  Future<Either<Failure, Unit>> _runMigration() async {
    final result = await _migrator();
    return result.map((PrayerAlarmMigrationOutcome outcome) {
      _isMigrated = true;
      _migrationFailure = outcome.legacyFailure;
      return unit;
    });
  }

  @override
  Future<Either<Failure, PrayerCalculationSettings>>
  getCalculationSettings() async {
    final ready = await _ensureMigrated();
    if (ready.isLeft()) {
      return ready.map((_) => PrayerCalculationSettings.cairo);
    }
    try {
      final model = await _dataSource.getSettings();
      return Right(model?.toDomain() ?? PrayerCalculationSettings.cairo);
    } catch (e) {
      return Left(
        Failure.cache(message: 'Failed to read calculation settings: $e'),
      );
    }
  }

  @override
  Future<Either<Failure, Unit>> saveCalculationSettings(
    PrayerCalculationSettings settings,
  ) async {
    final ready = await _ensureMigrated();
    if (ready.isLeft()) {
      return ready;
    }
    try {
      await _dataSource.saveSettings(
        PrayerCalculationSettingsHiveModel.fromDomain(settings),
      );
      return const Right(unit);
    } catch (e) {
      return Left(
        Failure.cache(message: 'Failed to save calculation settings: $e'),
      );
    }
  }

  @override
  Future<Either<Failure, List<PrayerAlarm>>> getAlarms() async {
    final ready = await _ensureMigrated();
    if (ready.isLeft()) {
      return ready.map((_) => const <PrayerAlarm>[]);
    }
    try {
      final stored = <Prayer, PrayerAlarm>{};
      for (final PrayerAlarmHiveModel model in await _dataSource.getAlarms()) {
        final decoded = model.toDomain();
        final PrayerAlarm? alarm = decoded.toNullable();
        if (alarm == null) {
          return Left(decoded.swap().getOrElse((_) => _invalidAlarm));
        }
        stored[alarm.prayer] = alarm;
      }
      return Right(<PrayerAlarm>[
        for (final Prayer prayer in Prayer.values)
          stored[prayer] ?? PrayerAlarm.defaultFor(prayer),
      ]);
    } catch (e) {
      return Left(Failure.cache(message: 'Failed to read prayer alarms: $e'));
    }
  }

  @override
  Future<Either<Failure, Unit>> saveAlarm(PrayerAlarm alarm) async {
    final ready = await _ensureMigrated();
    if (ready.isLeft()) {
      return ready;
    }
    try {
      await _dataSource.saveAlarms(<PrayerAlarmHiveModel>[
        PrayerAlarmHiveModel.fromDomain(alarm),
      ]);
      return const Right(unit);
    } catch (e) {
      return Left(Failure.cache(message: 'Failed to save prayer alarm: $e'));
    }
  }

  @override
  Future<Failure?> takeMigrationFailure() async {
    final Failure? failure = _migrationFailure;
    _migrationFailure = null;
    return failure;
  }

  static const Failure _invalidAlarm = Failure.cache(
    message: 'Stored prayer alarm is invalid.',
  );
}
