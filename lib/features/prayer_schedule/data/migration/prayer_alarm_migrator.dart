import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/datasources/prayer_alarm_local_data_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/fajr_alarm_config_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_alarm_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_calculation_settings_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config_mapping.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';
import 'package:fpdart/fpdart.dart';

/// What the migration did on this run.
enum PrayerAlarmMigrationStatus {
  alreadyMigrated,
  migratedFromV1,
  freshInstall,

  /// The v1.0 data was unreadable, so defaults were written instead.
  recoveredWithDefaults,
}

class PrayerAlarmMigrationOutcome {
  const PrayerAlarmMigrationOutcome(this.status, {this.legacyFailure});

  final PrayerAlarmMigrationStatus status;

  /// Set only for [PrayerAlarmMigrationStatus.recoveredWithDefaults].
  final Failure? legacyFailure;
}

/// Copies the v1.0 Fajr config (`fajr_alarm_config_box`) into the v1.1 boxes:
/// shared settings plus the Fajr alarm, with the other five prayers off.
///
/// The old box is only read. The completion marker is written last, so a run
/// cut short is repeated in full, while a finished migration is never run
/// again and cannot overwrite later edits.
class PrayerAlarmMigrator {
  const PrayerAlarmMigrator(this._dataSource);

  final PrayerAlarmLocalDataSource _dataSource;

  Future<Either<Failure, PrayerAlarmMigrationOutcome>> call() async {
    try {
      if (await _dataSource.isMigrationComplete()) {
        return const Right(
          PrayerAlarmMigrationOutcome(
            PrayerAlarmMigrationStatus.alreadyMigrated,
          ),
        );
      }

      FajrAlarmConfigHiveModel? legacy;
      Failure? legacyFailure;
      try {
        legacy = await _dataSource.readLegacyFajrConfig();
      } catch (e) {
        legacyFailure = Failure.cache(
          message: 'Could not read the v1.0 Fajr alarm config: $e',
        );
      }

      final settings = legacy?.toDomain().toCalculationSettings();
      final fajr = legacy?.toDomain().toFajrAlarm();

      await _dataSource.saveSettings(
        PrayerCalculationSettingsHiveModel.fromDomain(
          settings ?? PrayerCalculationSettings.cairo,
        ),
      );
      await _dataSource.saveAlarms(<PrayerAlarmHiveModel>[
        for (final Prayer prayer in Prayer.values)
          PrayerAlarmHiveModel.fromDomain(
            prayer == Prayer.fajr && fajr != null
                ? fajr
                : PrayerAlarm.defaultFor(prayer),
          ),
      ]);
      await _dataSource.markMigrationComplete();

      return Right(
        PrayerAlarmMigrationOutcome(
          legacy != null
              ? PrayerAlarmMigrationStatus.migratedFromV1
              : legacyFailure != null
              ? PrayerAlarmMigrationStatus.recoveredWithDefaults
              : PrayerAlarmMigrationStatus.freshInstall,
          legacyFailure: legacyFailure,
        ),
      );
    } catch (e) {
      return Left(Failure.cache(message: 'Prayer alarm migration failed: $e'));
    }
  }
}
