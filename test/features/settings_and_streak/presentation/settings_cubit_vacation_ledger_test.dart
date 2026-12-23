import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/get_next_fajr_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/reschedule_tomorrow_fajr_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/sync_prayer_alarms_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/activate_vacation_mode_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/auto_resume_vacation_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/cancel_future_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/get_settings_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/get_streak_stats_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/trigger_dry_run_alarm_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/update_settings_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/cubit/settings_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../prayer_schedule/support/fake_alarm_platform.dart';
import '../../prayer_schedule/support/fake_prayer_alarm_repository.dart';
import '../../prayer_schedule/support/fake_prayer_schedule_repository.dart';
import '../support/in_memory_fakes.dart';

void main() {
  final now = DateTime(2026, 11, 14, 12);

  SettingsCubit buildCubit(
    InMemorySettingsAndStreakRepository settings,
    InMemoryAlarmOccurrenceRepository ledger, {
    RescheduleTomorrowFajrUseCase? reschedule,
  }) => SettingsCubit(
    getSettings: GetSettingsUseCase(settings),
    getStreakStats: GetStreakStatsUseCase(settings),
    updateSettings: UpdateSettingsUseCase(settings),
    activateVacationMode: ActivateVacationModeUseCase(settings),
    autoResumeVacation: AutoResumeVacationUseCase(settings),
    triggerDryRunAlarm: TriggerDryRunAlarmUseCase(settings),
    cancelFutureOccurrences: CancelFutureOccurrencesUseCase(ledger),
    rescheduleTomorrowFajr: reschedule,
    nowProvider: () => now,
  );

  test(
    'activating vacation drops the future Fajr but keeps one already due',
    () async {
      final ledger = InMemoryAlarmOccurrenceRepository();
      await ledger.save(fajrAt(DateTime(2026, 11, 14, 5)));
      await ledger.save(fajrAt(DateTime(2026, 11, 15, 5)));
      final cubit = buildCubit(InMemorySettingsAndStreakRepository(), ledger);

      await cubit.activateVacationMode(
        3,
        nextFajrAlarmAt: DateTime(2026, 11, 15, 5),
      );

      expect(ledger.all, [fajrAt(DateTime(2026, 11, 14, 5))]);
      await cubit.close();
    },
  );

  test(
    'activating vacation resyncs native alarms to start after it ends',
    () async {
      final settings = InMemorySettingsAndStreakRepository();
      final schedule = FakePrayerScheduleRepository();
      final platform = FakeAlarmPlatform();
      final calculate = Calculate30DayScheduleUseCase(schedule);
      final cubit = buildCubit(
        settings,
        InMemoryAlarmOccurrenceRepository(),
        reschedule: RescheduleTomorrowFajrUseCase(
          repository: schedule,
          calculate30DaySchedule: calculate,
          getNextFajrAlarm: const GetNextFajrAlarmUseCase(),
          syncAlarms: SyncPrayerAlarmsUseCase(
            alarms: FakePrayerAlarmRepository(),
            schedule: schedule,
            settings: settings,
            platform: platform,
            calculate30DaySchedule: calculate,
          ),
        ),
      );

      await cubit.activateVacationMode(3);

      final end = settings.settings.vacationMode!.endDate;
      expect(platform.lastSync, hasLength(7));
      expect(
        platform.lastSync.every((o) => o.scheduledAt.isAfter(end)),
        isTrue,
      );
      await cubit.close();
    },
  );
}
