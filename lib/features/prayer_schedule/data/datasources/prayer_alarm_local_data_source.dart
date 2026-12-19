import 'package:fajr_alarm/features/prayer_schedule/data/models/fajr_alarm_config_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_alarm_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_alarm_hive_type_ids.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_calculation_settings_hive_model.dart';
import 'package:hive_ce/hive.dart';

/// Local persistence for the six prayer alarms, their shared settings and the
/// v1.0 migration marker.
abstract interface class PrayerAlarmLocalDataSource {
  Future<PrayerCalculationSettingsHiveModel?> getSettings();
  Future<void> saveSettings(PrayerCalculationSettingsHiveModel settings);
  Future<List<PrayerAlarmHiveModel>> getAlarms();
  Future<void> saveAlarms(List<PrayerAlarmHiveModel> alarms);

  /// Reads the v1.0 Fajr config without ever writing to its box. Throws when
  /// the stored data cannot be read.
  Future<FajrAlarmConfigHiveModel?> readLegacyFajrConfig();

  Future<bool> isMigrationComplete();
  Future<void> markMigrationComplete();
}

/// `hive_ce` implementation with explicit adapters and typed boxes.
class PrayerAlarmLocalDataSourceImpl implements PrayerAlarmLocalDataSource {
  PrayerAlarmLocalDataSourceImpl(this._hive);

  static const String settingsBoxName = 'prayer_calculation_settings_box';
  static const String alarmsBoxName = 'prayer_alarms_box';
  static const String migrationBoxName = 'prayer_alarm_migration_box';
  static const String legacyConfigBoxName = 'fajr_alarm_config_box';

  static const String _settingsKey = 'current';
  static const String _legacyConfigKey = 'current_config';
  static const String _migrationKey = 'v1_0_fajr_config_migrated';

  final HiveInterface _hive;

  void _ensureAdaptersRegistered() {
    if (!_hive.isAdapterRegistered(
      PrayerAlarmHiveTypeIds.calculationSettings,
    )) {
      _hive.registerAdapter(const PrayerCalculationSettingsHiveAdapter());
    }
    if (!_hive.isAdapterRegistered(PrayerAlarmHiveTypeIds.prayerAlarm)) {
      _hive.registerAdapter(const PrayerAlarmHiveAdapter());
    }
    if (!_hive.isAdapterRegistered(PrayerAlarmHiveTypeIds.legacyFajrConfig)) {
      _hive.registerAdapter(const FajrAlarmConfigHiveAdapter());
    }
  }

  Future<Box<T>> _open<T>(String name) async {
    _ensureAdaptersRegistered();
    if (_hive.isBoxOpen(name)) {
      return _hive.box<T>(name);
    }
    return _hive.openBox<T>(name);
  }

  @override
  Future<PrayerCalculationSettingsHiveModel?> getSettings() async {
    final box = await _open<PrayerCalculationSettingsHiveModel>(
      settingsBoxName,
    );
    return box.get(_settingsKey);
  }

  @override
  Future<void> saveSettings(PrayerCalculationSettingsHiveModel settings) async {
    final box = await _open<PrayerCalculationSettingsHiveModel>(
      settingsBoxName,
    );
    await box.put(_settingsKey, settings);
  }

  @override
  Future<List<PrayerAlarmHiveModel>> getAlarms() async {
    final box = await _open<PrayerAlarmHiveModel>(alarmsBoxName);
    return box.values.toList(growable: false);
  }

  @override
  Future<void> saveAlarms(List<PrayerAlarmHiveModel> alarms) async {
    final box = await _open<PrayerAlarmHiveModel>(alarmsBoxName);
    await box.putAll(<String, PrayerAlarmHiveModel>{
      for (final PrayerAlarmHiveModel alarm in alarms)
        '${alarm.prayerIndex}': alarm,
    });
  }

  @override
  Future<FajrAlarmConfigHiveModel?> readLegacyFajrConfig() async {
    final box = await _open<FajrAlarmConfigHiveModel>(legacyConfigBoxName);
    return box.get(_legacyConfigKey);
  }

  @override
  Future<bool> isMigrationComplete() async {
    final box = await _open<int>(migrationBoxName);
    return box.get(_migrationKey) == 1;
  }

  @override
  Future<void> markMigrationComplete() async {
    final box = await _open<int>(migrationBoxName);
    await box.put(_migrationKey, 1);
  }
}
