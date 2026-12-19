import 'dart:io';

import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/datasources/prayer_alarm_local_data_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/migration/prayer_alarm_migrator.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_alarm_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_alarm_hive_type_ids.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/repositories/prayer_alarm_repository_impl.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';
import 'package:fajr_alarm/features/settings_and_streak/data/datasources/settings_local_data_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  late Directory tempDir;
  late PrayerAlarmLocalDataSourceImpl dataSource;
  late PrayerAlarmRepositoryImpl repository;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fajr_alarm_repo_test_');
    Hive.init(tempDir.path);
    dataSource = PrayerAlarmLocalDataSourceImpl(Hive);
    repository = PrayerAlarmRepositoryImpl(
      dataSource,
      PrayerAlarmMigrator(dataSource),
    );
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  PrayerAlarm medium(Prayer prayer) => PrayerAlarm.defaultFor(prayer)
      .withStrictness(AlarmStrictness.medium, challenge: AlarmChallenge.barcode)
      .getOrElse((_) => throw 'invalid')
      .withLegacyTiming(const AlarmTiming.fixed(hour: 13, minute: 5))
      .withEnabled(isEnabled: true);

  test('every alarm field survives a restart', () async {
    final asr = medium(Prayer.asr);
    final light = PrayerAlarm.defaultFor(Prayer.isha).withLegacyTiming(
      const AlarmTiming.relative(
        direction: AdhanOffsetDirection.before,
        minutes: 15,
      ),
    );
    await repository.saveAlarm(asr);
    await repository.saveAlarm(light);
    await Hive.close();
    Hive.init(tempDir.path);
    final reopened = PrayerAlarmLocalDataSourceImpl(Hive);
    final fresh = PrayerAlarmRepositoryImpl(
      reopened,
      PrayerAlarmMigrator(reopened),
    );

    final alarms = (await fresh.getAlarms()).getOrElse((_) => throw 'alarms');

    expect(alarms.firstWhere((a) => a.prayer == Prayer.asr), asr);
    expect(alarms.firstWhere((a) => a.prayer == Prayer.isha), light);
  });

  test('saving one alarm leaves the other five as they were', () async {
    await repository.saveAlarm(medium(Prayer.maghrib));

    final alarms = (await repository.getAlarms()).getOrElse(
      (_) => throw 'alarms',
    );

    expect(alarms, hasLength(6));
    expect(alarms.first, PrayerAlarm.defaultFor(Prayer.fajr));
  });

  test('settings round-trip including a missing city', () async {
    const settings = PrayerCalculationSettings(
      latitude: 40.7,
      longitude: -74,
      method: FajrCalculationMethod.northAmerica,
      madhab: FajrMadhab.hanafi,
    );
    await repository.saveCalculationSettings(settings);

    final loaded = await repository.getCalculationSettings();

    expect(loaded.getOrElse((_) => throw 'settings'), settings);
  });

  test(
    'a stored alarm that breaks a rule is reported, not silently replaced',
    () async {
      await repository.getAlarms();
      await dataSource.saveAlarms([
        PrayerAlarmHiveModel(
          prayerIndex: Prayer.fajr.index,
          isEnabled: true,
          isFixedTime: false,
          directionIndex: 1,
          offsetMinutes: 0,
          hour: 0,
          minute: 0,
          strictnessIndex: AlarmStrictness.light.index,
          challengeIndex: PrayerAlarmHiveModel.noChallengeIndex,
        ),
      ]);

      final result = await repository.getAlarms();

      result.fold(
        (f) => expect(f, isA<CacheFailure>()),
        (_) => fail('Expected a CacheFailure for the invalid Fajr alarm'),
      );
    },
  );

  test('typeIds are unique across the whole app', () {
    final ids = <int>[
      SettingsHiveTypeIds.userSettings,
      SettingsHiveTypeIds.streakStats,
      SettingsHiveTypeIds.vacationModeConfig,
      PrayerAlarmHiveTypeIds.legacyScheduleCache,
      PrayerAlarmHiveTypeIds.legacyFajrConfig,
      PrayerAlarmHiveTypeIds.calculationSettings,
      PrayerAlarmHiveTypeIds.prayerAlarm,
      PrayerAlarmHiveTypeIds.scheduleDay,
      30,
    ];

    expect(ids.toSet(), hasLength(ids.length));
  });
}
