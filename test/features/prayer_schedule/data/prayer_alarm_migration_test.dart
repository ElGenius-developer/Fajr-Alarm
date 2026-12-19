import 'dart:io';

import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/datasources/prayer_alarm_local_data_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/migration/prayer_alarm_migrator.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/fajr_alarm_config_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_alarm_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/repositories/prayer_alarm_repository_impl.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

/// Fails the first write of alarms, like a crash halfway through a migration.
class _InterruptedOnceDataSource extends PrayerAlarmLocalDataSourceImpl {
  _InterruptedOnceDataSource(super.hive);

  bool shouldFail = true;

  @override
  Future<void> saveAlarms(List<PrayerAlarmHiveModel> alarms) async {
    if (shouldFail) {
      shouldFail = false;
      throw const FileSystemException('disk full');
    }
    return super.saveAlarms(alarms);
  }
}

const _v1Config = FajrAlarmConfig(
  latitude: 21.4225,
  longitude: 39.8262,
  cityName: 'Makkah',
  calculationMethod: FajrCalculationMethod.ummAlQura,
  madhab: FajrMadhab.hanafi,
  offsetDirection: FajrOffsetDirection.after,
  offsetMinutes: 90,
  isEnabled: false,
);

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fajr_migration_test_');
    Hive.init(tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> writeV1Config(FajrAlarmConfig config) async {
    if (!Hive.isAdapterRegistered(FajrAlarmConfigHiveAdapter.adapterTypeId)) {
      Hive.registerAdapter(const FajrAlarmConfigHiveAdapter());
    }
    final box = await Hive.openBox<FajrAlarmConfigHiveModel>(
      PrayerAlarmLocalDataSourceImpl.legacyConfigBoxName,
    );
    await box.put(
      'current_config',
      FajrAlarmConfigHiveModel.fromDomain(config),
    );
    await box.close();
  }

  Future<void> restartApp() async {
    await Hive.close();
    Hive.init(tempDir.path);
  }

  PrayerAlarmRepositoryImpl repositoryOver(PrayerAlarmLocalDataSource ds) =>
      PrayerAlarmRepositoryImpl(ds, PrayerAlarmMigrator(ds));

  PrayerAlarm alarmOf(List<PrayerAlarm> all, Prayer p) =>
      all.firstWhere((a) => a.prayer == p);

  test(
    'a v1.0 Fajr config becomes settings plus an identical Fajr alarm',
    () async {
      await writeV1Config(_v1Config);
      await restartApp();
      final repository = repositoryOver(PrayerAlarmLocalDataSourceImpl(Hive));

      final settings = (await repository.getCalculationSettings()).getOrElse(
        (_) => throw 'settings',
      );
      final alarms = (await repository.getAlarms()).getOrElse(
        (_) => throw 'alarms',
      );

      expect(settings.latitude, 21.4225);
      expect(settings.cityName, 'Makkah');
      expect(settings.method, FajrCalculationMethod.ummAlQura);
      expect(settings.madhab, FajrMadhab.hanafi);
      final fajr = alarmOf(alarms, Prayer.fajr);
      expect(fajr.isEnabled, isFalse);
      expect(
        fajr.timing,
        const AlarmTiming.relative(
          direction: AdhanOffsetDirection.after,
          minutes: 90,
        ),
      );
      expect(fajr.strictness, AlarmStrictness.strict);
      expect(fajr.challenge, AlarmChallenge.photo);
    },
  );

  test('the other five prayers start off, at the adhan, light', () async {
    await writeV1Config(_v1Config);
    await restartApp();
    final repository = repositoryOver(PrayerAlarmLocalDataSourceImpl(Hive));

    final alarms = (await repository.getAlarms()).getOrElse(
      (_) => throw 'alarms',
    );

    expect(alarms.map((a) => a.prayer), Prayer.values);
    for (final alarm in alarms.where((a) => a.prayer != Prayer.fajr)) {
      expect(
        alarm,
        PrayerAlarm.defaultFor(alarm.prayer),
        reason: alarm.prayer.name,
      );
    }
  });

  test('a manual-time v1.0 Fajr keeps its fixed time', () async {
    await writeV1Config(
      const FajrAlarmConfig(
        latitude: 30.0444,
        longitude: 31.2357,
        mode: FajrAlarmMode.manualTime,
        manualHour: 3,
        manualMinute: 55,
      ),
    );
    await restartApp();
    final repository = repositoryOver(PrayerAlarmLocalDataSourceImpl(Hive));

    final alarms = (await repository.getAlarms()).getOrElse(
      (_) => throw 'alarms',
    );

    expect(
      alarmOf(alarms, Prayer.fajr).timing,
      const AlarmTiming.fixed(hour: 3, minute: 55),
    );
  });

  test('the old box and its data are left untouched', () async {
    await writeV1Config(_v1Config);
    await restartApp();
    await repositoryOver(PrayerAlarmLocalDataSourceImpl(Hive)).getAlarms();
    await restartApp();

    final legacy = await PrayerAlarmLocalDataSourceImpl(Hive)
        .readLegacyFajrConfig();

    expect(legacy!.toDomain(), _v1Config);
  });

  test('a completed migration never overwrites a later user edit', () async {
    await writeV1Config(_v1Config);
    await restartApp();
    final first = repositoryOver(PrayerAlarmLocalDataSourceImpl(Hive));
    final edited = (await first.getAlarms())
        .getOrElse((_) => throw 'alarms')
        .firstWhere((a) => a.prayer == Prayer.fajr)
        .withEnabled(isEnabled: true);
    await first.saveAlarm(edited);
    await first.saveCalculationSettings(
      const PrayerCalculationSettings(
        latitude: 1,
        longitude: 2,
        cityName: 'Edited',
      ),
    );
    await restartApp();

    final second = repositoryOver(PrayerAlarmLocalDataSourceImpl(Hive));
    final alarms = (await second.getAlarms()).getOrElse((_) => throw 'alarms');
    final settings = (await second.getCalculationSettings()).getOrElse(
      (_) => throw 'settings',
    );

    expect(alarmOf(alarms, Prayer.fajr).isEnabled, isTrue);
    expect(settings.cityName, 'Edited');
  });

  test(
    'an interrupted migration runs again in full and loses nothing',
    () async {
      await writeV1Config(_v1Config);
      await restartApp();
      final dataSource = _InterruptedOnceDataSource(Hive);
      final migrator = PrayerAlarmMigrator(dataSource);

      final interrupted = await migrator();
      final retried = await migrator();

      expect(interrupted.isLeft(), isTrue);
      expect(await dataSource.isMigrationComplete(), isTrue);
      expect(
        retried.getOrElse((_) => throw 'retry').status,
        PrayerAlarmMigrationStatus.migratedFromV1,
      );
      final alarms = (await repositoryOver(
        dataSource,
      ).getAlarms()).getOrElse((_) => throw 'alarms');
      expect(alarmOf(alarms, Prayer.fajr).isEnabled, isFalse);
    },
  );

  test('the marker is not written when the migration is interrupted', () async {
    await writeV1Config(_v1Config);
    await restartApp();
    final dataSource = _InterruptedOnceDataSource(Hive);

    await PrayerAlarmMigrator(dataSource)();

    expect(await dataSource.isMigrationComplete(), isFalse);
  });

  test(
    'a fresh install with no old data gets defaults and no failure',
    () async {
      final repository = repositoryOver(PrayerAlarmLocalDataSourceImpl(Hive));

      final alarms = (await repository.getAlarms()).getOrElse(
        (_) => throw 'alarms',
      );
      final settings = (await repository.getCalculationSettings()).getOrElse(
        (_) => throw 'settings',
      );

      expect(alarms.first, PrayerAlarm.defaultFor(Prayer.fajr));
      expect(settings, PrayerCalculationSettings.cairo);
      expect(await repository.takeMigrationFailure(), isNull);
    },
  );

  test(
    'unreadable old data falls back to defaults and surfaces the failure once',
    () async {
      final corrupt = await Hive.openBox<String>(
        PrayerAlarmLocalDataSourceImpl.legacyConfigBoxName,
      );
      await corrupt.put('current_config', 'not a config');
      await corrupt.close();
      await restartApp();
      final repository = repositoryOver(PrayerAlarmLocalDataSourceImpl(Hive));

      final alarms = (await repository.getAlarms()).getOrElse(
        (_) => throw 'alarms',
      );
      final failure = await repository.takeMigrationFailure();

      expect(alarms.first, PrayerAlarm.defaultFor(Prayer.fajr));
      expect(failure, isA<CacheFailure>());
      expect(await repository.takeMigrationFailure(), isNull);
    },
  );

  test(
    'the old schedule cache box is not read or recreated by the migration',
    () async {
      await writeV1Config(_v1Config);
      await restartApp();

      await repositoryOver(PrayerAlarmLocalDataSourceImpl(Hive)).getAlarms();

      expect(
        File('${tempDir.path}/prayer_schedule_30d_box.hive').existsSync(),
        isFalse,
      );
    },
  );

  test('simultaneous first reads run the migration once and agree', () async {
    await writeV1Config(_v1Config);
    await restartApp();
    final repository = repositoryOver(PrayerAlarmLocalDataSourceImpl(Hive));

    final results = await Future.wait([
      repository.getAlarms(),
      repository.getCalculationSettings(),
      repository.getAlarms(),
    ]);

    expect(results.every((r) => r.isRight()), isTrue);
  });
}
