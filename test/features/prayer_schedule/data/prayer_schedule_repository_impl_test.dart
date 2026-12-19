import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/datasources/prayer_schedule_local_data_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_schedule_day_hive_model.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/repositories/prayer_schedule_repository_impl.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../support/fake_prayer_alarm_repository.dart';

class MockPrayerScheduleLocalDataSource extends Mock
    implements PrayerScheduleLocalDataSource {}

class MockAlarmPlatformRepository extends Mock
    implements AlarmPlatformRepository {}

void main() {
  late MockPrayerScheduleLocalDataSource mockDataSource;
  late FakePrayerAlarmRepository alarms;
  late PrayerScheduleRepositoryImpl repository;

  setUpAll(() {
    registerFallbackValue(<PrayerScheduleDayHiveModel>[]);
  });

  setUp(() {
    mockDataSource = MockPrayerScheduleLocalDataSource();
    alarms = FakePrayerAlarmRepository();
    repository = PrayerScheduleRepositoryImpl(mockDataSource, alarms);
  });

  group('PrayerScheduleRepositoryImpl', () {
    test('getCached30DaySchedule maps models to domain entities', () async {
      final entity = PrayerSchedule(
        date: DateTime(2026, 5, 1),
        fajrTime: DateTime(2026, 5, 1, 4, 15),
        sunriseTime: DateTime(2026, 5, 1, 5, 45),
        dhuhrTime: DateTime(2026, 5, 1, 12, 0),
        asrTime: DateTime(2026, 5, 1, 15, 30),
        maghribTime: DateTime(2026, 5, 1, 18, 40),
        ishaTime: DateTime(2026, 5, 1, 20, 5),
      );
      when(() => mockDataSource.get30DaySchedule()).thenAnswer(
        (_) async => [PrayerScheduleDayHiveModel.fromDomain(entity)],
      );

      final result = await repository.getCached30DaySchedule();

      expect(result.isRight(), isTrue);
      expect(result.getOrElse((_) => const []), [entity]);
    });

    test('getCached30DaySchedule returns CacheFailure on exception', () async {
      when(() => mockDataSource.get30DaySchedule())
          .thenThrow(Exception('disk corrupt'));

      final result = await repository.getCached30DaySchedule();

      result.fold(
        (failure) => expect(failure, isA<CacheFailure>()),
        (_) => fail('Expected CacheFailure'),
      );
    });

    test('saveNextScheduledAlarm schedules OS alarm when non-null', () async {
      final mockPlatform = MockAlarmPlatformRepository();
      final wiredRepo = PrayerScheduleRepositoryImpl(
        mockDataSource,
        alarms,
        alarmPlatformRepository: mockPlatform,
      );
      final target = DateTime(2026, 5, 1, 4, 15);
      when(() => mockDataSource.saveNextScheduledAlarm(target))
          .thenAnswer((_) async {});
      when(
        () => mockPlatform.scheduleAlarm(scheduledAt: target, isDryRun: false),
      ).thenAnswer((_) async => const Right(unit));

      final result = await wiredRepo.saveNextScheduledAlarm(target);

      expect(result, const Right<Failure, Unit>(unit));
      verify(() => mockDataSource.saveNextScheduledAlarm(target)).called(1);
      verify(
        () => mockPlatform.scheduleAlarm(scheduledAt: target, isDryRun: false),
      ).called(1);
    });

    test('disabling the alarm cancels only the next Fajr so a pending snooze survives', () async {
      final mockPlatform = MockAlarmPlatformRepository();
      final wiredRepo = PrayerScheduleRepositoryImpl(
        mockDataSource,
        alarms,
        alarmPlatformRepository: mockPlatform,
      );
      when(() => mockDataSource.saveNextScheduledAlarm(null))
          .thenAnswer((_) async {});
      when(() => mockPlatform.cancelNextFajrAlarm())
          .thenAnswer((_) async => const Right(unit));

      final result = await wiredRepo.saveNextScheduledAlarm(null);

      expect(result, const Right<Failure, Unit>(unit));
      verify(() => mockDataSource.saveNextScheduledAlarm(null)).called(1);
      verify(() => mockPlatform.cancelNextFajrAlarm()).called(1);
      verifyNever(() => mockPlatform.cancelAllAlarms());
    });

    test('saveNextScheduledAlarm propagates platform failure', () async {
      final mockPlatform = MockAlarmPlatformRepository();
      final wiredRepo = PrayerScheduleRepositoryImpl(
        mockDataSource,
        alarms,
        alarmPlatformRepository: mockPlatform,
      );
      final target = DateTime(2026, 5, 1, 4, 15);
      when(() => mockDataSource.saveNextScheduledAlarm(target))
          .thenAnswer((_) async {});
      when(
        () => mockPlatform.scheduleAlarm(scheduledAt: target, isDryRun: false),
      ).thenAnswer(
        (_) async => const Left(Failure.permission(message: 'Denied')),
      );

      final result = await wiredRepo.saveNextScheduledAlarm(target);

      result.fold(
        (failure) => expect(failure, isA<PermissionFailure>()),
        (_) => fail('Expected PermissionFailure'),
      );
    });

    test(
      'save30DaySchedule delegates to local data source and handles errors',
      () async {
        final entity = PrayerSchedule(
          date: DateTime(2026, 5, 1),
          fajrTime: DateTime(2026, 5, 1, 4, 15),
          sunriseTime: DateTime(2026, 5, 1, 5, 45),
          dhuhrTime: DateTime(2026, 5, 1, 12, 0),
          asrTime: DateTime(2026, 5, 1, 15, 30),
          maghribTime: DateTime(2026, 5, 1, 18, 40),
          ishaTime: DateTime(2026, 5, 1, 20, 5),
        );
        when(() => mockDataSource.save30DaySchedule(any()))
            .thenAnswer((_) async {});

        final ok = await repository.save30DaySchedule([entity]);
        expect(ok, const Right<Failure, Unit>(unit));

        when(() => mockDataSource.save30DaySchedule(any()))
            .thenThrow(Exception('write err'));
        final err = await repository.save30DaySchedule([entity]);
        err.fold(
          (f) => expect(f, isA<CacheFailure>()),
          (_) => fail('Expected CacheFailure'),
        );
      },
    );

    test(
      'getNextScheduledAlarm returns stored alarm and handles errors',
      () async {
        final target = DateTime(2026, 5, 2, 4, 14);
        when(() => mockDataSource.getNextScheduledAlarm())
            .thenAnswer((_) async => target);

        final ok = await repository.getNextScheduledAlarm();
        expect(ok, Right<Failure, DateTime?>(target));

        when(() => mockDataSource.getNextScheduledAlarm())
            .thenThrow(Exception('read err'));
        final err = await repository.getNextScheduledAlarm();
        err.fold(
          (f) => expect(f, isA<CacheFailure>()),
          (_) => fail('Expected CacheFailure'),
        );
      },
    );

    test(
      'saveNextScheduledAlarm returns CacheFailure when local save throws',
      () async {
        when(() => mockDataSource.saveNextScheduledAlarm(any()))
            .thenThrow(Exception('write err'));

        final err = await repository.saveNextScheduledAlarm(
          DateTime(2026, 5, 2, 4, 14),
        );
        err.fold(
          (f) => expect(f, isA<CacheFailure>()),
          (_) => fail('Expected CacheFailure'),
        );
      },
    );

    test(
      'save30DaySchedule delegates to local data source and handles errors',
      () async {
        final entity = PrayerSchedule(
          date: DateTime(2026, 5, 1),
          fajrTime: DateTime(2026, 5, 1, 4, 15),
          sunriseTime: DateTime(2026, 5, 1, 5, 45),
          dhuhrTime: DateTime(2026, 5, 1, 12, 0),
          asrTime: DateTime(2026, 5, 1, 15, 30),
          maghribTime: DateTime(2026, 5, 1, 18, 40),
          ishaTime: DateTime(2026, 5, 1, 20, 5),
        );
        when(() => mockDataSource.save30DaySchedule(any()))
            .thenAnswer((_) async {});

        final ok = await repository.save30DaySchedule([entity]);
        expect(ok, const Right<Failure, Unit>(unit));

        when(() => mockDataSource.save30DaySchedule(any()))
            .thenThrow(Exception('write err'));
        final err = await repository.save30DaySchedule([entity]);
        err.fold(
          (f) => expect(f, isA<CacheFailure>()),
          (_) => fail('Expected CacheFailure'),
        );
      },
    );

    test(
      'getNextScheduledAlarm returns stored alarm and handles errors',
      () async {
        final target = DateTime(2026, 5, 2, 4, 14);
        when(() => mockDataSource.getNextScheduledAlarm())
            .thenAnswer((_) async => target);

        final ok = await repository.getNextScheduledAlarm();
        expect(ok, Right<Failure, DateTime?>(target));

        when(() => mockDataSource.getNextScheduledAlarm())
            .thenThrow(Exception('read err'));
        final err = await repository.getNextScheduledAlarm();
        err.fold(
          (f) => expect(f, isA<CacheFailure>()),
          (_) => fail('Expected CacheFailure'),
        );
      },
    );

    test(
      'saveNextScheduledAlarm returns CacheFailure when local save throws',
      () async {
        when(() => mockDataSource.saveNextScheduledAlarm(any()))
            .thenThrow(Exception('write err'));

        final err = await repository.saveNextScheduledAlarm(
          DateTime(2026, 5, 2, 4, 14),
        );
        err.fold(
          (f) => expect(f, isA<CacheFailure>()),
          (_) => fail('Expected CacheFailure'),
        );
      },
    );

    test(
      'getAlarmConfig reads as the default config when nothing was saved',
      () async {
        final result = await repository.getAlarmConfig();

        expect(
          result.getOrElse(
            (_) => const FajrAlarmConfig(latitude: 0, longitude: 0),
          ),
          PrayerScheduleRepositoryImpl.defaultConfig,
        );
      },
    );

    test(
      'saveAlarmConfig then getAlarmConfig round-trips a Fajr config',
      () async {
        const custom = FajrAlarmConfig(
          latitude: 21.4225,
          longitude: 39.8262,
          cityName: 'Makkah',
          calculationMethod: FajrCalculationMethod.ummAlQura,
          madhab: FajrMadhab.hanafi,
          offsetDirection: FajrOffsetDirection.before,
          offsetMinutes: 20,
          isEnabled: false,
        );

        final saved = await repository.saveAlarmConfig(custom);
        final loaded = await repository.getAlarmConfig();

        expect(saved, const Right<Failure, Unit>(unit));
        expect(loaded, const Right<Failure, FajrAlarmConfig>(custom));
      },
    );

    test(
      'saveAlarmConfig leaves the other five prayer alarms untouched',
      () async {
        final dhuhr = PrayerAlarm.defaultFor(Prayer.dhuhr)
            .withEnabled(isEnabled: true);
        await alarms.saveAlarm(dhuhr);

        await repository.saveAlarmConfig(
          PrayerScheduleRepositoryImpl.defaultConfig.copyWith(isEnabled: false),
        );

        expect(alarms.alarms[Prayer.dhuhr], dhuhr);
      },
    );

    test(
      'saveAlarmConfig keeps the challenge the Fajr alarm already has',
      () async {
        final barcodeFajr = PrayerAlarm.defaultFor(Prayer.fajr)
            .withChallenge(AlarmChallenge.barcode)
            .getOrElse((_) => throw StateError('invalid'));
        await alarms.saveAlarm(barcodeFajr);

        await repository.saveAlarmConfig(
          PrayerScheduleRepositoryImpl.defaultConfig.copyWith(
            offsetDirection: FajrOffsetDirection.after,
            offsetMinutes: 10,
          ),
        );

        expect(alarms.alarms[Prayer.fajr]!.challenge, AlarmChallenge.barcode);
      },
    );

    test(
      'getAlarmConfig and saveAlarmConfig surface alarm storage failures',
      () async {
        alarms.failure = const Failure.cache(message: 'disk');

        final read = await repository.getAlarmConfig();
        final write = await repository.saveAlarmConfig(
          PrayerScheduleRepositoryImpl.defaultConfig,
        );

        expect(read.isLeft(), isTrue);
        expect(write.isLeft(), isTrue);
      },
    );
  });
}
