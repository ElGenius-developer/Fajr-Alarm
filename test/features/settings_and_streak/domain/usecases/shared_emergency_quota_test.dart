import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/router/app_router.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/streak_stats.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/consume_emergency_quota_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_alarm_completion_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/in_memory_fakes.dart';

void main() {
  late InMemorySettingsAndStreakRepository settings;
  const stats = StreakStats(currentStreak: 5, longestStreak: 9, totalAlarms: 9);

  setUp(() async {
    await sl.reset();
    settings = InMemorySettingsAndStreakRepository(stats: stats);
    sl
      ..registerSingleton(ConsumeEmergencyQuotaUseCase(settings))
      ..registerSingleton(
        RecordAlarmCompletionUseCase(
          settings,
          InMemoryAlarmOccurrenceRepository(),
        ),
      );
  });

  tearDown(sl.reset);

  test('overrides on different prayers draw from one monthly quota', () async {
    await finalizeEmergencyOverride(isDryRun: false, prayer: Prayer.asr);
    await finalizeEmergencyOverride(isDryRun: false, prayer: Prayer.isha);

    expect(settings.settings.remainingEmergencyQuota, 1);
  });

  test('an override on another prayer leaves the Fajr streak', () async {
    await finalizeEmergencyOverride(isDryRun: false, prayer: Prayer.asr);

    expect(settings.stats, stats);
  });
}
