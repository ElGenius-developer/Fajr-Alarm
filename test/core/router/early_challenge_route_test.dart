import 'dart:async';
import 'dart:math';

import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/core/l10n/app_localization_delegates.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/router/app_router.dart';
import 'package:fajr_alarm/core/router/early_challenge_route.dart';
import 'package:fajr_alarm/core/router/light_check_alarm_inbox.dart';
import 'package:fajr_alarm/core/time/monotonic_clock.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/active_alarm_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/complete_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/emergency_override_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/snooze_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/start_relentless_ringing_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_bloc.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/deferred_alarm_triggers.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/challenge_mode.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/repositories/challenge_verification_repository.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/light_evaluator.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/math_problem_generator.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/measure_light_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/resolve_offline_fallback_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_bathroom_barcode_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_prayer_rug_photo_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_standing_math_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_state.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/light_check_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/pages/challenge_page.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/repositories/no_active_alarm_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/active_alarm_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/alarm_occurrence.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_alarm_completion_usecase.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../features/alarm_ringing/support/session_fakes.dart';
import '../../features/challenge_verification/support/light_fakes.dart';
import '../../features/prayer_schedule/support/alarms_harness.dart';
import '../../features/settings_and_streak/support/in_memory_fakes.dart';

class _MockPlatform extends Mock implements AlarmPlatformRepository {}

class _MockVerification extends Mock
    implements ChallengeVerificationRepository {}

class _ManualClock implements MonotonicClock {
  @override
  Duration elapsed = Duration.zero;

  @override
  int get elapsedMilliseconds => elapsed.inMilliseconds;
}

class _ActiveAlarms implements ActiveAlarmRepository {
  final StreamController<ActiveOccurrence?> changes =
      StreamController<ActiveOccurrence?>.broadcast();

  @override
  Future<Either<Failure, ActiveOccurrence?>> read() async => const Right(null);

  @override
  Stream<ActiveOccurrence?> watch() => changes.stream;
}

class _ScriptedChallenge extends ChallengeCubit {
  _ScriptedChallenge(ChallengeVerificationRepository repository)
    : super(
        verifyPrayerRugPhoto: VerifyPrayerRugPhotoUseCase(repository),
        verifyBathroomBarcode: VerifyBathroomBarcodeUseCase(repository),
        verifyStandingMath: VerifyStandingMathUseCase(repository),
        resolveOfflineFallback: ResolveOfflineFallbackUseCase(repository),
        mathProblemGenerator: MathProblemGenerator(Random(1)),
        repository: repository,
      );

  void succeedWithBarcode() => emit(
    state.copyWith(
      mode: ChallengeMode.bathroomBarcode,
      status: ChallengeStatus.verified,
    ),
  );
}

const Key _retry = Key('light_check_retry_button');
const Key _full = Key('light_check_full_challenge_button');
const Key _done = Key('light_check_done_button');

void main() {
  final DateTime due = DateTime.now().subtract(const Duration(minutes: 2));
  final DateTime scheduledAt = DateTime.fromMillisecondsSinceEpoch(
    due.millisecondsSinceEpoch,
  );

  late _MockPlatform platform;
  late FakeLightCheckRepository camera;
  late InMemorySettingsAndStreakRepository settings;
  late InMemoryAlarmOccurrenceRepository ledger;
  late RecordingOutcomes outcomes;
  late _ActiveAlarms activeAlarms;
  late _ManualClock clock;
  late GoRouter router;

  setUpAll(() {
    registerFallbackValue(Prayer.fajr);
    registerFallbackValue(AlarmStrictness.strict);
    registerFallbackValue(DateTime(2026));
  });

  setUp(() async {
    await sl.reset();
    platform = _MockPlatform();
    camera = FakeLightCheckRepository();
    settings = InMemorySettingsAndStreakRepository();
    ledger = InMemoryAlarmOccurrenceRepository();
    await ledger.save(fajrAt(scheduledAt));
    outcomes = RecordingOutcomes();
    activeAlarms = _ActiveAlarms();
    clock = _ManualClock();

    Future<Either<Failure, Unit>> ok(_) async => const Right(unit);
    when(platform.stopRinging).thenAnswer(ok);
    when(platform.disableScreenPinning).thenAnswer(ok);
    when(platform.enableScreenPinning).thenAnswer(ok);
    when(
      () => platform.endActiveAlarm(
        prayer: any(named: 'prayer'),
        scheduledAt: any(named: 'scheduledAt'),
        isDryRun: any(named: 'isDryRun'),
      ),
    ).thenAnswer(ok);
    when(
      () => platform.startRinging(
        isDryRun: any(named: 'isDryRun'),
        prayer: any(named: 'prayer'),
        scheduledAt: any(named: 'scheduledAt'),
        strictness: any(named: 'strictness'),
      ),
    ).thenAnswer(ok);
    when(
      () => platform.scheduleSnoozeAlarm(
        at: any(named: 'at'),
        isDryRun: any(named: 'isDryRun'),
        prayer: any(named: 'prayer'),
        occurrenceAt: any(named: 'occurrenceAt'),
        strictness: any(named: 'strictness'),
      ),
    ).thenAnswer(ok);
    when(platform.consumePendingAlarmTrigger)
        .thenAnswer((_) async => const Right(null));

    final verification = _MockVerification();
    when(verification.watchTiltAngle).thenAnswer((_) => const Stream.empty());

    sl
      ..registerFactory<PrayerAlarmsCubit>(() => AlarmsHarness().cubit())
      ..registerSingleton<ActiveAlarmSource>(const NoActiveAlarmSource())
      ..registerSingleton<AlarmPlatformRepository>(platform)
      ..registerSingleton<ActiveAlarmRepository>(activeAlarms)
      ..registerSingleton<AlarmOutcomeRecorder>(outcomes)
      ..registerSingleton<AlarmNavigator>(AlarmNavigator())
      ..registerSingleton<LightCheckAlarmInbox>(LightCheckAlarmInbox())
      ..registerSingleton<DeferredAlarmTriggers>(DeferredAlarmTriggers())
      ..registerSingleton<CompleteAlarmUseCase>(CompleteAlarmUseCase(platform))
      ..registerSingleton<RecordAlarmCompletionUseCase>(
        RecordAlarmCompletionUseCase(settings, ledger),
      )
      ..registerFactory<LightCheckCubit>(
        () => LightCheckCubit(
          measureLight: MeasureLightUseCase(camera, const LightEvaluator()),
        ),
      )
      ..registerFactory<ChallengeCubit>(() => _ScriptedChallenge(verification))
      ..registerFactory<AlarmRingingBloc>(
        () => AlarmRingingBloc(
          clock: clock,
          platformRepository: platform,
          snoozeAlarmUseCase: SnoozeAlarmUseCase(platform),
          startRelentlessRingingUseCase: StartRelentlessRingingUseCase(
            platform,
          ),
          emergencyOverrideUseCase: EmergencyOverrideUseCase(platform),
          completeAlarmUseCase: sl<CompleteAlarmUseCase>(),
        ),
      );
  });

  tearDown(() => sl.reset());

  String path() =>
      router.routerDelegate.currentConfiguration.last.matchedLocation;

  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> pumpApp(WidgetTester tester, String initialLocation) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    router = createAppRouter(initialLocation: initialLocation);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await settle(tester);
  }

  AlarmTrigger trigger({Prayer prayer = Prayer.fajr, bool isDryRun = false}) =>
      AlarmTrigger(
        isDryRun: isDryRun,
        snoozeUsed: true,
        prayer: prayer,
        scheduledAt: scheduledAt,
      );

  Future<void> ringSnoozeAndStart(
    WidgetTester tester, {
    bool isDryRun = false,
  }) async {
    await pumpApp(
      tester,
      alarmRingingLocation(
        AlarmTrigger(
          isDryRun: isDryRun,
          snoozeUsed: false,
          scheduledAt: scheduledAt,
        ),
        remainingOverrides: 3,
      ),
    );
    await tester.tap(find.byIcon(Icons.snooze));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.camera_alt_outlined));
    await settle(tester);
  }

  Future<void> measure(WidgetTester tester, int luma) async {
    camera.frames(flatGrid(luma));
    await settle(tester);
  }

  Future<void> ring(WidgetTester tester, [AlarmTrigger? alarm]) async {
    showOrDeferAlarm(router, alarm ?? trigger());
    await settle(tester);
  }

  // The challenge screen leaves a camera timeout behind.
  Future<void> drainChallenge(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  }

  void verifyEndedOnce() => verify(
    () => platform.endActiveAlarm(
      prayer: Prayer.fajr,
      scheduledAt: scheduledAt,
      isDryRun: false,
    ),
  ).called(1);

  void verifyNotEnded() => verifyNever(
    () => platform.endActiveAlarm(
      prayer: any(named: 'prayer'),
      scheduledAt: any(named: 'scheduledAt'),
      isDryRun: any(named: 'isDryRun'),
    ),
  );

  testWidgets('passing during a snooze ends the alarm as a light completion', (
    tester,
  ) async {
    await ringSnoozeAndStart(tester);

    await measure(tester, 200);

    verifyEndedOnce();
    expect(path(), AppRoutes.schedule);
    expect(settings.stats.currentStreak, 1);
    expect(ledger.all.single.status, OccurrenceStatus.completed);
    expect(ledger.all.single.method, CompletionMethod.light);
    expect(camera.isWatching, isFalse);
  });

  testWidgets('a ring during the check keeps it, and passing ends the alarm', (
    tester,
  ) async {
    await ringSnoozeAndStart(tester);
    await measure(tester, 10);
    await tester.tap(find.byKey(_retry));
    await settle(tester);

    await ring(tester);

    expect(path(), AppRoutes.lightCheck);
    expect(camera.watchCount, 2);
    await measure(tester, 200);
    verifyEndedOnce();
    expect(path(), AppRoutes.schedule);
    expect(settings.stats.completedAlarms, 1);
  });

  testWidgets('failing while the alarm rings requires the full challenge', (
    tester,
  ) async {
    await ringSnoozeAndStart(tester);
    await ring(tester);

    await measure(tester, 10);

    expect(find.byKey(_retry), findsNothing);
    expect(find.byKey(_full), findsOneWidget);
    expect(
      find.text('The alarm is ringing, so the full challenge is now required.'),
      findsOneWidget,
    );
  });

  testWidgets('the snooze running out keeps the check and rings under it', (
    tester,
  ) async {
    await ringSnoozeAndStart(tester);

    clock.elapsed = const Duration(minutes: 5);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    await measure(tester, 10);

    verify(
      () => platform.startRinging(
        isDryRun: false,
        prayer: Prayer.fajr,
        scheduledAt: scheduledAt,
        strictness: AlarmStrictness.strict,
      ),
    ).called(2);
    expect(path(), AppRoutes.lightCheck);
    expect(find.byKey(_retry), findsNothing);
  });

  testWidgets('leaving the check returns to the snooze with nothing ended', (
    tester,
  ) async {
    await ringSnoozeAndStart(tester);

    await tester.pageBack();
    await settle(tester);

    verifyNotEnded();
    expect(find.textContaining('05:00'), findsOneWidget);
    expect(camera.isWatching, isFalse);
    expect(settings.stats.totalAlarms, 0);
  });

  testWidgets('full challenge after two failures frees the camera first', (
    tester,
  ) async {
    await ringSnoozeAndStart(tester);
    await measure(tester, 10);
    await tester.tap(find.byKey(_retry));
    await settle(tester);
    await measure(tester, 10);

    await tester.tap(find.byKey(_full));
    await settle(tester);

    expect(path(), AppRoutes.challenge);
    expect(find.byType(ChallengePage), findsOneWidget);
    expect(camera.releaseCount, 2);
    verifyNotEnded();

    await drainChallenge(tester);
  });

  testWidgets('a full challenge stores the method that passed it', (
    tester,
  ) async {
    await pumpApp(
      tester,
      '${AppRoutes.challenge}?dryRun=false&prayer=fajr'
      '&scheduledAt=${scheduledAt.millisecondsSinceEpoch}',
    );
    final context = tester.element(find.byType(ChallengePage));

    (context.read<ChallengeCubit>() as _ScriptedChallenge).succeedWithBarcode();
    await settle(tester);

    expect(ledger.all.single.method, CompletionMethod.barcode);

    await drainChallenge(tester);
  });

  testWidgets('another prayer ringing during the check is shown after it', (
    tester,
  ) async {
    await ringSnoozeAndStart(tester);
    await ring(tester, trigger(prayer: Prayer.dhuhr));
    expect(path(), AppRoutes.lightCheck);

    await measure(tester, 200);

    expect(path(), AppRoutes.alarmRinging);
    expect(
      router.routeInformationProvider.value.uri.queryParameters['prayer'],
      'dhuhr',
    );
  });

  testWidgets('a dry run shows its measured values and counts nothing', (
    tester,
  ) async {
    await ringSnoozeAndStart(tester, isDryRun: true);

    await measure(tester, 200);

    expect(find.textContaining('200'), findsOneWidget);
    expect(path(), AppRoutes.lightCheck);
    expect(settings.stats.totalAlarms, 0);
    expect(ledger.all.single.status, OccurrenceStatus.pending);
    expect(outcomes.records, isEmpty);

    await tester.tap(find.byKey(_done));
    await settle(tester);
    expect(path(), AppRoutes.schedule);
  });

  testWidgets('another alarm does not wait for a passed dry run', (
    tester,
  ) async {
    await ringSnoozeAndStart(tester, isDryRun: true);
    await measure(tester, 200);

    await ring(tester, trigger(prayer: Prayer.dhuhr));

    expect(path(), AppRoutes.alarmRinging);
  });

  group('from the home card', () {
    ActiveOccurrence active(
      ActiveAlarmState state, {
      AlarmStrictness strictness = AlarmStrictness.medium,
    }) => ActiveOccurrence(
      prayer: Prayer.asr,
      scheduledAt: scheduledAt,
      strictness: strictness,
      state: state,
      nextRingAt: DateTime.now().add(const Duration(minutes: 4)),
    );

    testWidgets('a snoozed alarm opens the light check', (tester) async {
      await pumpApp(tester, AppRoutes.schedule);

      startChallengeFromHome(
        sl<AlarmNavigator>(),
        active(ActiveAlarmState.snoozed),
      );
      await settle(tester);

      expect(path(), AppRoutes.lightCheck);
    });

    testWidgets('a ringing alarm opens the full challenge', (tester) async {
      await pumpApp(tester, AppRoutes.schedule);

      startChallengeFromHome(
        sl<AlarmNavigator>(),
        active(ActiveAlarmState.ringing),
      );
      await settle(tester);

      expect(path(), AppRoutes.challenge);

      await drainChallenge(tester);
    });

    testWidgets('a ring seen only by the native state forbids a retry', (
      tester,
    ) async {
      await pumpApp(tester, AppRoutes.schedule);
      startChallengeFromHome(
        sl<AlarmNavigator>(),
        active(ActiveAlarmState.snoozed),
      );
      await settle(tester);

      activeAlarms.changes.add(active(ActiveAlarmState.ringing));
      await settle(tester);
      await measure(tester, 10);

      expect(find.byKey(_retry), findsNothing);
    });

    testWidgets('leaving after it rang opens the ringing alarm', (
      tester,
    ) async {
      when(
        () => platform.startRinging(
          isDryRun: any(named: 'isDryRun'),
          prayer: any(named: 'prayer'),
          scheduledAt: any(named: 'scheduledAt'),
        ),
      ).thenAnswer((_) async => const Right(unit));
      await pumpApp(tester, AppRoutes.schedule);
      startChallengeFromHome(
        sl<AlarmNavigator>(),
        active(ActiveAlarmState.snoozed),
      );
      await settle(tester);
      await ring(tester, trigger(prayer: Prayer.asr));

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(path(), AppRoutes.alarmRinging);
      verifyNotEnded();
    });
  });
}
