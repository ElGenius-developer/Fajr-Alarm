import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/activate_vacation_mode_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/auto_resume_vacation_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/cancel_future_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/get_settings_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/get_streak_stats_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/trigger_dry_run_alarm_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/update_settings_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/cubit/settings_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_fakes.dart';

void main() {
  final now = DateTime(2026, 11, 14, 12);

  SettingsCubit buildCubit(
    InMemorySettingsAndStreakRepository settings,
    InMemoryAlarmOccurrenceRepository ledger,
  ) => SettingsCubit(
    getSettings: GetSettingsUseCase(settings),
    getStreakStats: GetStreakStatsUseCase(settings),
    updateSettings: UpdateSettingsUseCase(settings),
    activateVacationMode: ActivateVacationModeUseCase(settings),
    autoResumeVacation: AutoResumeVacationUseCase(settings),
    triggerDryRunAlarm: TriggerDryRunAlarmUseCase(settings),
    cancelFutureOccurrences: CancelFutureOccurrencesUseCase(ledger),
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
}
