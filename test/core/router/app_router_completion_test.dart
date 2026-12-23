import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/finished_alarm.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/settle_finished_alarms_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/core/l10n/app_localization_delegates.dart';
import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/router/app_router.dart';
import 'package:fajr_alarm/core/time/monotonic_clock.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/complete_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/emergency_override_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/snooze_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/start_relentless_ringing_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_bloc.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_schedule_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/get_next_fajr_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/reschedule_tomorrow_fajr_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/streak_stats.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/user_settings.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/settings_and_streak_repository.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/consume_emergency_quota_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_alarm_completion_usecase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/deferred_alarm_triggers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../features/alarm_ringing/support/session_fakes.dart';
import '../../features/settings_and_streak/support/in_memory_fakes.dart';

class _MockAlarmPlatformRepository extends Mock
    implements AlarmPlatformRepository {}

class _MockSettingsRepository extends Mock
    implements SettingsAndStreakRepository {}

class _MockPrayerScheduleRepository extends Mock
    implements PrayerScheduleRepository {}

void main() {
  late _MockAlarmPlatformRepository alarmRepo;
  late _MockSettingsRepository settingsRepo;
  late _MockPrayerScheduleRepository scheduleRepo;

  setUpAll(() {
    registerFallbackValue(const StreakStats());
    registerFallbackValue(const UserSettings());
    registerFallbackValue(Prayer.fajr);
    registerFallbackValue(AlarmStrictness.strict);
  });

  setUp(() async {
    await sl.reset();
    alarmRepo = _MockAlarmPlatformRepository();
    settingsRepo = _MockSettingsRepository();
    scheduleRepo = _MockPrayerScheduleRepository();

    when(() => alarmRepo.stopRinging())
        .thenAnswer((_) async => const Right(unit));
    when(() => alarmRepo.disableScreenPinning())
        .thenAnswer((_) async => const Right(unit));
    when(
      () => alarmRepo.endActiveAlarm(
        prayer: any(named: 'prayer'),
        scheduledAt: any(named: 'scheduledAt'),
        isDryRun: any(named: 'isDryRun'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    when(
      () => alarmRepo.startRinging(
        isDryRun: any(named: 'isDryRun'),
        prayer: any(named: 'prayer'),
        scheduledAt: any(named: 'scheduledAt'),
        strictness: any(named: 'strictness'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    when(() => alarmRepo.enableScreenPinning())
        .thenAnswer((_) async => const Right(unit));

    when(() => settingsRepo.getStreakStats())
        .thenAnswer((_) async => const Right(StreakStats()));
    when(() => settingsRepo.saveStreakStats(any())).thenAnswer((inv) async {
      return Right(inv.positionalArguments.first as StreakStats);
    });
    when(() => settingsRepo.getSettings())
        .thenAnswer((_) async => const Right(UserSettings()));
    when(() => settingsRepo.saveSettings(any())).thenAnswer((inv) async {
      return Right(inv.positionalArguments.first as UserSettings);
    });

    when(() => scheduleRepo.getAlarmConfig()).thenAnswer(
      (_) async =>
          const Right(FajrAlarmConfig(latitude: 30.0444, longitude: 31.2357)),
    );
    when(() => scheduleRepo.getCached30DaySchedule())
        .thenAnswer((_) async => const Right([]));
    when(() => scheduleRepo.save30DaySchedule(any()))
        .thenAnswer((_) async => const Right(unit));
    when(() => scheduleRepo.saveNextScheduledAlarm(any()))
        .thenAnswer((_) async => const Right(unit));

    sl
      ..registerLazySingleton<AlarmPlatformRepository>(() => alarmRepo)
      ..registerLazySingleton<CompleteAlarmUseCase>(
        () => CompleteAlarmUseCase(alarmRepo),
      )
      ..registerLazySingleton<RecordAlarmCompletionUseCase>(
        () => RecordAlarmCompletionUseCase(
          settingsRepo,
          InMemoryAlarmOccurrenceRepository(),
        ),
      )
      ..registerLazySingleton<ConsumeEmergencyQuotaUseCase>(
        () => ConsumeEmergencyQuotaUseCase(settingsRepo),
      )
      ..registerLazySingleton<RescheduleTomorrowFajrUseCase>(
        () => RescheduleTomorrowFajrUseCase(
          repository: scheduleRepo,
          calculate30DaySchedule: Calculate30DayScheduleUseCase(scheduleRepo),
          getNextFajrAlarm: const GetNextFajrAlarmUseCase(),
        ),
      )
      ..registerFactory<AlarmRingingBloc>(
        () => AlarmRingingBloc(
          clock: SystemMonotonicClock(),
          platformRepository: alarmRepo,
          snoozeAlarmUseCase: SnoozeAlarmUseCase(alarmRepo),
          startRelentlessRingingUseCase: StartRelentlessRingingUseCase(
            alarmRepo,
          ),
          emergencyOverrideUseCase: EmergencyOverrideUseCase(alarmRepo),
          completeAlarmUseCase: sl<CompleteAlarmUseCase>(),
        ),
      );
  });

  tearDown(() async {
    await sl.reset();
  });

  test(
    'finalizeChallengeCompletion stops alarm, records streak, and reschedules',
    () async {
      await finalizeChallengeCompletion(
        isDryRun: false,
        startedAt: DateTime.now().subtract(const Duration(seconds: 30)),
      );

      verify(() => alarmRepo.stopRinging()).called(1);
      verify(() => alarmRepo.disableScreenPinning()).called(1);
      verify(
        () => alarmRepo.endActiveAlarm(
          prayer: Prayer.fajr,
          scheduledAt: null,
          isDryRun: false,
        ),
      ).called(1);
      verifyNever(() => alarmRepo.cancelAllAlarms());
      verify(() => settingsRepo.saveStreakStats(any())).called(1);
      verify(() => scheduleRepo.saveNextScheduledAlarm(any())).called(1);
    },
  );

  test(
    'finishing a Dhuhr alarm ends only Dhuhr and leaves the Fajr streak alone',
    () async {
      final ringing = DateTime(2026, 5, 6, 12);

      await finalizeChallengeCompletion(
        isDryRun: false,
        prayer: Prayer.dhuhr,
        scheduledAt: ringing,
      );

      verify(
        () => alarmRepo.endActiveAlarm(
          prayer: Prayer.dhuhr,
          scheduledAt: ringing,
          isDryRun: false,
        ),
      ).called(1);
      verifyNever(() => alarmRepo.cancelAllAlarms());
      verifyNever(() => settingsRepo.saveStreakStats(any()));
    },
  );

  test(
    'finalizeEmergencyOverride consumes quota and reschedules for real alarm',
    () async {
      await finalizeEmergencyOverride(isDryRun: false);

      verify(() => settingsRepo.saveSettings(any())).called(1);
      verify(() => settingsRepo.saveStreakStats(any())).called(1);
      verify(() => scheduleRepo.saveNextScheduledAlarm(any())).called(1);
    },
  );

  testWidgets(
    '/alarm-ringing with autoTrigger dispatches AlarmTriggered and shows ringing UI',
    (tester) async {
      final router = createAppRouter(
        initialLocation:
            '${AppRoutes.alarmRinging}?autoTrigger=true&dryRun=true',
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      );
      await tester.pumpAndSettle();

      verify(() => alarmRepo.startRinging(isDryRun: true)).called(1);
      expect(find.text('Dry-Run Test Alarm'), findsOneWidget);
      expect(find.text('Time for Fajr!'), findsOneWidget);
    },
  );

  group('a second alarm while one is on screen', () {
    AlarmTrigger trigger(Prayer prayer, DateTime at) => AlarmTrigger(
      isDryRun: false,
      snoozeUsed: false,
      prayer: prayer,
      scheduledAt: at,
    );

    final noon = DateTime(2026, 5, 6, 12);
    final afternoon = DateTime(2026, 5, 6, 12, 2);

    GoRouter ringingDhuhr() {
      final router = createAppRouter(
        initialLocation: alarmRingingLocation(
          trigger(Prayer.dhuhr, noon),
          remainingOverrides: 3,
        ),
      );
      addTearDown(router.dispose);
      return router;
    }

    setUp(() {
      sl.registerLazySingleton<DeferredAlarmTriggers>(
        DeferredAlarmTriggers.new,
      );
      when(() => alarmRepo.consumePendingAlarmTrigger())
          .thenAnswer((_) async => const Right(null));
    });

    test('is kept and shown after the first one ends', () async {
      showOrDeferAlarm(ringingDhuhr(), trigger(Prayer.asr, afternoon));

      final next = await locationAfterAlarm();

      expect(Uri.parse(next).queryParameters['prayer'], 'asr');
    });

    test('is not kept when it is the alarm already on screen', () async {
      showOrDeferAlarm(ringingDhuhr(), trigger(Prayer.dhuhr, noon));

      expect(await locationAfterAlarm(), AppRoutes.schedule);
    });

    test('does not reopen the alarm that just ended', () async {
      final answers = <AlarmTrigger?>[trigger(Prayer.dhuhr, noon), null];
      when(() => alarmRepo.consumePendingAlarmTrigger())
          .thenAnswer((_) async => Right(answers.removeAt(0)));

      final next = await locationAfterAlarm(ended: trigger(Prayer.dhuhr, noon));

      expect(next, AppRoutes.schedule);
    });

    testWidgets('restarts ringing for the next prayer', (tester) async {
      final router = ringingDhuhr();
      await tester.pumpWidget(
        MaterialApp.router(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      );
      await tester.pumpAndSettle();

      router.go(
        alarmRingingLocation(
          trigger(Prayer.asr, afternoon),
          remainingOverrides: 3,
        ),
      );
      await tester.pumpAndSettle();

      verify(
        () => alarmRepo.startRinging(
          isDryRun: false,
          prayer: Prayer.asr,
          scheduledAt: afternoon,
          strictness: AlarmStrictness.strict,
        ),
      ).called(1);
    });
  });

  group('alarm outcomes', () {
    final ringing = DateTime(2026, 5, 6, 12);
    late FakeRingSessions sessions;
    late RecordingOutcomes outcomes;

    setUp(() {
      sessions = FakeRingSessions();
      outcomes = RecordingOutcomes();
      sl
        ..registerLazySingleton<AlarmOutcomeRecorder>(() => outcomes)
        ..registerLazySingleton<SettleFinishedAlarmsUseCase>(
          () => SettleFinishedAlarmsUseCase(sessions, outcomes),
        );
    });

    Future<void> complete({bool isDryRun = false}) =>
        finalizeChallengeCompletion(
          isDryRun: isDryRun,
          prayer: Prayer.dhuhr,
          scheduledAt: ringing,
        );

    test('a finished challenge is recorded once as completed', () async {
      await complete();

      expect(outcomes.records, [
        (Prayer.dhuhr, ringing, AlarmOutcome.completed),
      ]);
    });

    test('an occurrence already missed is not also completed', () async {
      sessions.finished = [
        FinishedAlarm(
          prayer: Prayer.dhuhr,
          scheduledAt: ringing,
          outcome: AlarmOutcome.missed,
          at: ringing,
        ),
      ];

      await complete();

      expect(outcomes.records, [(Prayer.dhuhr, ringing, AlarmOutcome.missed)]);
    });

    test('an emergency override is recorded as overridden', () async {
      await finalizeEmergencyOverride(
        isDryRun: false,
        prayer: Prayer.dhuhr,
        scheduledAt: ringing,
      );

      expect(outcomes.records.single.$3, AlarmOutcome.overridden);
    });

    test('a dry run is never recorded', () async {
      await complete(isDryRun: true);

      expect(outcomes.records, isEmpty);
    });
  });

  group('a strict alarm while another screen is up', () {
    final at = DateTime(2026, 5, 6, 12);

    AlarmTrigger trigger(Prayer prayer, AlarmStrictness strictness) =>
        AlarmTrigger(
          isDryRun: false,
          snoozeUsed: false,
          prayer: prayer,
          scheduledAt: at,
          strictness: strictness,
        );

    GoRouter routerAt(String location) {
      final router = createAppRouter(initialLocation: location);
      addTearDown(router.dispose);
      return router;
    }

    setUp(() {
      sl.registerLazySingleton<DeferredAlarmTriggers>(
        DeferredAlarmTriggers.new,
      );
    });

    test(
      'rings when its own challenge was opened from the home card',
      () async {
        final router = routerAt(
          challengeLocation(
            ActiveOccurrence(
              prayer: Prayer.fajr,
              scheduledAt: at,
              strictness: AlarmStrictness.strict,
              state: ActiveAlarmState.snoozed,
            ),
          ),
        );

        showOrDeferAlarm(router, trigger(Prayer.fajr, AlarmStrictness.strict));
        await Future<void>.delayed(Duration.zero);

        verify(
          () => alarmRepo.startRinging(
            isDryRun: false,
            prayer: Prayer.fajr,
            scheduledAt: at,
            strictness: AlarmStrictness.strict,
          ),
        ).called(1);
      },
    );

    test('takes over a light ringing page and keeps it for later', () {
      final router = routerAt(
        alarmRingingLocation(
          trigger(Prayer.asr, AlarmStrictness.light),
          remainingOverrides: 3,
        ),
      );

      showOrDeferAlarm(router, trigger(Prayer.fajr, AlarmStrictness.strict));

      expect(
        router.routeInformationProvider.value.uri.queryParameters['prayer'],
        'fajr',
      );
      expect(sl<DeferredAlarmTriggers>().takeNext()?.prayer, Prayer.asr);
    });

    test('the challenge wake-up time starts at the occurrence', () {
      final location = challengeLocation(
        ActiveOccurrence(
          prayer: Prayer.fajr,
          scheduledAt: at,
          strictness: AlarmStrictness.strict,
          state: ActiveAlarmState.ringing,
        ),
      );

      expect(
        Uri.parse(location).queryParameters['startedAt'],
        '${at.millisecondsSinceEpoch}',
      );
    });

    test('a finished alarm is no longer waiting to be shown', () async {
      final sessions = FakeRingSessions()
        ..finished = [
          FinishedAlarm(
            prayer: Prayer.asr,
            scheduledAt: at,
            outcome: AlarmOutcome.missed,
            at: at,
          ),
        ];
      sl.registerLazySingleton<SettleFinishedAlarmsUseCase>(
        () => SettleFinishedAlarmsUseCase(
          sessions,
          RecordingOutcomes(),
          onFinished: (a) => sl<DeferredAlarmTriggers>().removeFinished(
            a.prayer,
            a.scheduledAt,
          ),
        ),
      );
      sl<DeferredAlarmTriggers>().add(
        trigger(Prayer.asr, AlarmStrictness.medium),
      );
      when(() => alarmRepo.consumePendingAlarmTrigger())
          .thenAnswer((_) async => const Right(null));

      expect(await locationAfterAlarm(), AppRoutes.schedule);
    });

    test('a miss settled before the challenge ended stays a miss', () async {
      final sessions = FakeRingSessions()
        ..finished = [
          FinishedAlarm(
            prayer: Prayer.dhuhr,
            scheduledAt: at,
            outcome: AlarmOutcome.missed,
            at: at,
          ),
        ];
      final outcomes = RecordingOutcomes();
      final settle = SettleFinishedAlarmsUseCase(sessions, outcomes);
      sl
        ..registerLazySingleton<AlarmOutcomeRecorder>(() => outcomes)
        ..registerLazySingleton<SettleFinishedAlarmsUseCase>(() => settle);
      await settle();

      await finalizeChallengeCompletion(
        isDryRun: false,
        prayer: Prayer.dhuhr,
        scheduledAt: at,
      );

      expect(outcomes.records, [(Prayer.dhuhr, at, AlarmOutcome.missed)]);
    });
  });
}
