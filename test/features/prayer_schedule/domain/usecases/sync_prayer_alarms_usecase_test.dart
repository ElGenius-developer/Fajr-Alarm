import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/sync_prayer_alarms_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/user_settings.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/vacation_mode_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/get_next_fajr_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/is_within_pre_fajr_lock_window_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/reschedule_tomorrow_fajr_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/update_fajr_alarm_config_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/update_prayer_alarm_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../settings_and_streak/support/in_memory_fakes.dart';
import '../../support/fake_alarm_platform.dart';
import '../../support/fake_prayer_alarm_repository.dart';
import '../../support/fake_prayer_schedule_repository.dart';

void main() {
  late FakePrayerAlarmRepository alarms;
  late FakePrayerScheduleRepository schedule;
  late InMemorySettingsAndStreakRepository settings;
  late FakeAlarmPlatform platform;
  late SyncPrayerAlarmsUseCase sync;

  final now = DateTime(2026, 5, 6, 10);

  void enable(Prayer prayer) {
    alarms.alarms[prayer] = PrayerAlarm.defaultFor(prayer)
        .withEnabled(isEnabled: true);
  }

  setUp(() {
    alarms = FakePrayerAlarmRepository();
    schedule = FakePrayerScheduleRepository();
    settings = InMemorySettingsAndStreakRepository();
    platform = FakeAlarmPlatform();
    sync = SyncPrayerAlarmsUseCase(
      alarms: alarms,
      schedule: schedule,
      settings: settings,
      platform: platform,
      calculate30DaySchedule: Calculate30DayScheduleUseCase(schedule),
    );
  });

  test('sends a week of Fajr alarms and stores the next one', () async {
    final result = await sync(now: now);

    expect(platform.lastSync, hasLength(7));
    expect(schedule.nextAlarm, platform.lastSync.first.scheduledAt);
    expect(
      result.getOrElse((_) => throw StateError('failed')).nextFajr,
      schedule.nextAlarm,
    );
  });

  test('calculates the 30-day cache when it is empty', () async {
    await sync(now: now);

    expect(schedule.savedSchedules, 1);
    expect(schedule.cache, hasLength(30));
  });

  test('never schedules from a cache left by another location', () async {
    await sync(now: now);
    final DateTime cairo = platform.lastSync.first.scheduledAt;
    alarms.settings = const PrayerCalculationSettings(
      latitude: 51.5,
      longitude: -0.12,
    );

    await sync(now: now);

    expect(platform.lastSync.first.scheduledAt, isNot(cairo));
    expect(schedule.cache.first.fajrTime, isNot(cairo));
  });

  test('schedules nothing until onboarding is complete', () async {
    final gated = SyncPrayerAlarmsUseCase(
      alarms: alarms,
      schedule: schedule,
      settings: settings,
      platform: platform,
      calculate30DaySchedule: Calculate30DayScheduleUseCase(schedule),
      isSetupComplete: () async => false,
    );

    await gated(now: now);

    expect(platform.syncs, isEmpty);
    expect(schedule.cache, isEmpty);
  });

  test(
    'a sync that throws reports failure and the next one still runs',
    () async {
      platform.throwOnce = true;

      final first = await sync(now: now);
      final second = await sync(now: now);

      expect(first.isLeft(), isTrue);
      expect(second.isRight(), isTrue);
      expect(platform.lastSync, hasLength(7));
    },
  );

  test('turning on Dhuhr adds it and keeps every Fajr', () async {
    await sync(now: now);
    enable(Prayer.dhuhr);

    await sync(now: now);

    final prayers = platform.lastSync.map((o) => o.prayer).toSet();
    expect(prayers, {Prayer.fajr, Prayer.dhuhr});
    expect(
      platform.lastSync.where((o) => o.prayer == Prayer.fajr),
      hasLength(7),
    );
  });

  test('turning off Dhuhr leaves the Fajr alarms in the set', () async {
    enable(Prayer.dhuhr);
    await sync(now: now);
    alarms.alarms[Prayer.dhuhr] = alarms.alarms[Prayer.dhuhr]!.withEnabled(
      isEnabled: false,
    );

    await sync(now: now);

    expect(platform.lastSync.map((o) => o.prayer).toSet(), {Prayer.fajr});
    expect(platform.lastSync, hasLength(7));
  });

  test(
    'turning every prayer off sends an empty set and no next alarm',
    () async {
      await sync(now: now);
      alarms.alarms[Prayer.fajr] = alarms.alarms[Prayer.fajr]!.withEnabled(
        isEnabled: false,
      );

      await sync(now: now);

      expect(platform.lastSync, isEmpty);
      expect(schedule.nextAlarm, isNull);
    },
  );

  test('during vacation the window starts at its end', () async {
    final end = DateTime(2026, 5, 20, 8);
    settings.settings = UserSettings(
      vacationMode: VacationModeConfig(
        startDate: now,
        durationDays: 14,
        endDate: end,
      ),
    );

    await sync(now: now);

    expect(platform.lastSync, hasLength(7));
    expect(platform.lastSync.every((o) => o.scheduledAt.isAfter(end)), isTrue);
    expect(schedule.nextAlarm, platform.lastSync.first.scheduledAt);
  });

  test('ending the vacation brings the alarms back from tomorrow', () async {
    settings.settings = UserSettings(
      vacationMode: VacationModeConfig(
        startDate: now,
        durationDays: 14,
        endDate: DateTime(2026, 5, 20, 8),
      ),
    );
    await sync(now: now);

    settings.settings = const UserSettings();
    await sync(now: now);

    expect(
      platform.lastSync.first.scheduledAt.isBefore(DateTime(2026, 5, 8)),
      isTrue,
    );
  });

  test(
    'a platform alarm-limit failure is returned and the next Fajr kept',
    () async {
      platform.syncFailure = const Failure.alarmLimitReached(message: 'limit');

      final result = await sync(now: now);

      expect(
        result.swap().getOrElse((_) => throw StateError('no failure')),
        isA<AlarmLimitReachedFailure>(),
      );
      expect(schedule.nextAlarm, isNotNull);
    },
  );

  test('two quick syncs both finish and send the same set', () async {
    final first = sync(now: now);
    final second = sync(now: now);

    await Future.wait([first, second]);

    expect(platform.syncs, hasLength(2));
    expect(platform.syncs.first, platform.syncs.last);
  });

  group('callers resync every prayer', () {
    test('saving a Dhuhr alarm syncs without touching Fajr', () async {
      final update = UpdatePrayerAlarmUseCase(
        alarms: alarms,
        updateFajr: UpdateFajrAlarmConfigUseCase(
          repository: schedule,
          calculate30DaySchedule: Calculate30DayScheduleUseCase(schedule),
          getNextFajrAlarm: const GetNextFajrAlarmUseCase(),
          isWithinLockWindow: const IsWithinPreFajrLockWindowUseCase(),
        ),
        syncAlarms: sync,
      );

      await update(
        alarm: PrayerAlarm.defaultFor(Prayer.dhuhr)
            .withEnabled(isEnabled: true),
        now: now,
      );

      final prayers = platform.lastSync.map((o) => o.prayer).toSet();
      expect(prayers, {Prayer.fajr, Prayer.dhuhr});
      expect(alarms.alarms[Prayer.fajr]!.isEnabled, isTrue);
    });

    test('completing an alarm resyncs the next seven days', () async {
      final reschedule = RescheduleTomorrowFajrUseCase(
        repository: schedule,
        calculate30DaySchedule: Calculate30DayScheduleUseCase(schedule),
        getNextFajrAlarm: const GetNextFajrAlarmUseCase(),
        syncAlarms: sync,
      );

      final next = await reschedule(completedAt: now);

      expect(platform.lastSync, hasLength(7));
      expect(next.getOrElse((_) => null), platform.lastSync.first.scheduledAt);
    });
  });
}
