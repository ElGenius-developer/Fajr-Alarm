import 'dart:io';

import 'package:fajr_alarm/features/prayer_schedule/data/datasources/prayer_schedule_local_data_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_schedule_day_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  late Directory tempDir;
  late PrayerScheduleLocalDataSourceImpl dataSource;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fajr_schedule_hive_test_');
    Hive.init(tempDir.path);
    dataSource = PrayerScheduleLocalDataSourceImpl(Hive);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('PrayerScheduleLocalDataSourceImpl', () {
    test(
      'persists and retrieves 30-day schedule via explicit TypeAdapter',
      () async {
        final schedules = List.generate(
          30,
          (i) => PrayerScheduleDayHiveModel.fromDomain(
            PrayerSchedule(
              date: DateTime(2026, 5, 1 + i),
              fajrTime: DateTime(2026, 5, 1 + i, 4, 15),
              sunriseTime: DateTime(2026, 5, 1 + i, 5, 45),
              dhuhrTime: DateTime(2026, 5, 1 + i, 12, 0),
              asrTime: DateTime(2026, 5, 1 + i, 15, 30),
              maghribTime: DateTime(2026, 5, 1 + i, 18, 40),
              ishaTime: DateTime(2026, 5, 1 + i, 20, 5),
            ),
          ),
        );

        await dataSource.save30DaySchedule(schedules);
        final loaded = await dataSource.get30DaySchedule();

        expect(loaded, hasLength(30));
        expect(loaded.first.toDomain().date, DateTime(2026, 5, 1));
        expect(loaded.last.toDomain().date, DateTime(2026, 5, 30));
        expect(loaded.first.toDomain().fajrTime, DateTime(2026, 5, 1, 4, 15));
        expect(loaded.first.toDomain().ishaTime, DateTime(2026, 5, 1, 20, 5));
      },
    );

    test('persists and clears nextScheduledAlarm timestamp', () async {
      final alarmTime = DateTime(2026, 5, 2, 4, 10);

      await dataSource.saveNextScheduledAlarm(alarmTime);
      expect(await dataSource.getNextScheduledAlarm(), alarmTime);

      await dataSource.saveNextScheduledAlarm(null);
      expect(await dataSource.getNextScheduledAlarm(), isNull);
    });
  });
}
