import 'dart:math';

import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/core/l10n/app_localization_delegates.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/router/alarm_merger.dart';
import 'package:fajr_alarm/core/router/app_router.dart';
import 'package:fajr_alarm/core/router/light_check_alarm_inbox.dart';
import 'package:fajr_alarm/core/time/monotonic_clock.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/ring_session_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/complete_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/emergency_override_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/resolve_merged_alarm_usecase.dart';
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
import 'package:fajr_alarm/features/prayer_schedule/data/repositories/no_active_alarm_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/active_alarm_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/consume_emergency_quota_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_alarm_completion_usecase.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart' hide State;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../features/alarm_ringing/support/merged_fakes.dart';
import '../../features/alarm_ringing/support/recording_platform.dart';
import '../../features/alarm_ringing/support/session_fakes.dart';
import '../../features/challenge_verification/support/light_fakes.dart';
import '../../features/prayer_schedule/support/alarms_harness.dart';
import '../../features/settings_and_streak/support/in_memory_fakes.dart';

class _ManualClock implements MonotonicClock {
  @override
  Duration elapsed = Duration.zero;

  @override
  int get elapsedMilliseconds => elapsed.inMilliseconds;
}

/// Notes who native code says leads each time a medium alarm is held.
class _HeldSessions extends FakeRingSessions {
  _HeldSessions(this._native);

  final FakeMergedAlarms _native;
  final List<List<Prayer>> leadsAtHold = <List<Prayer>>[];

  @override
  Future<Either<Failure, Unit>> holdForChallenge({
    required Prayer prayer,
    required DateTime scheduledAt,
  }) {
    leadsAtHold.add(_native.due.map((a) => a.prayer).toList());
    return super.holdForChallenge(prayer: prayer, scheduledAt: scheduledAt);
  }
}

class _MockVerification extends Mock
    implements ChallengeVerificationRepository {}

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

  void succeed() => emit(
    state.copyWith(
      mode: ChallengeMode.bathroomBarcode,
      status: ChallengeStatus.verified,
    ),
  );
}

/// The app around merged alarms, over fakes of the platform and the storage.
class MergedAlarmHarness {
  final DateTime noon = DateTime.fromMillisecondsSinceEpoch(
    DateTime.now().subtract(const Duration(minutes: 4)).millisecondsSinceEpoch,
  );
  late final DateTime later = noon.add(const Duration(minutes: 1));
  late final DateTime latest = noon.add(const Duration(minutes: 2));

  final FakeMergedAlarms native = FakeMergedAlarms();
  late final RecordingPlatform platform = RecordingPlatform(native);
  final InMemorySettingsAndStreakRepository settings =
      InMemorySettingsAndStreakRepository();
  final RecordingOutcomes outcomes = RecordingOutcomes();
  final FakeLightCheckRepository camera = FakeLightCheckRepository();
  final _ManualClock _clock = _ManualClock();
  late final _HeldSessions _sessions = _HeldSessions(native);
  late GoRouter router;

  List<List<Prayer>> get leadsAtHold => _sessions.leadsAtHold;

  Future<void> register() async {
    await sl.reset();
    final _MockVerification verification = _MockVerification();
    when(verification.watchTiltAngle).thenAnswer((_) => const Stream.empty());
    sl
      ..registerFactory<PrayerAlarmsCubit>(() => AlarmsHarness().cubit())
      ..registerSingleton<ActiveAlarmSource>(const NoActiveAlarmSource())
      ..registerSingleton<AlarmPlatformRepository>(platform)
      ..registerSingleton<AlarmMerger>(
        AlarmMerger(ResolveMergedAlarmUseCase(native)),
      )
      ..registerSingleton<AlarmOutcomeRecorder>(outcomes)
      ..registerSingleton<AlarmNavigator>(AlarmNavigator())
      ..registerSingleton<RingSessionRepository>(_sessions)
      ..registerSingleton<LightCheckAlarmInbox>(LightCheckAlarmInbox())
      ..registerSingleton<DeferredAlarmTriggers>(DeferredAlarmTriggers())
      ..registerSingleton<CompleteAlarmUseCase>(CompleteAlarmUseCase(platform))
      ..registerSingleton<RecordAlarmCompletionUseCase>(
        RecordAlarmCompletionUseCase(
          settings,
          InMemoryAlarmOccurrenceRepository(),
        ),
      )
      ..registerSingleton<ConsumeEmergencyQuotaUseCase>(
        ConsumeEmergencyQuotaUseCase(settings),
      )
      ..registerFactory<LightCheckCubit>(
        () => LightCheckCubit(
          measureLight: MeasureLightUseCase(camera, const LightEvaluator()),
        ),
      )
      ..registerFactory<ChallengeCubit>(() => _ScriptedChallenge(verification))
      ..registerFactory<AlarmRingingBloc>(
        () => AlarmRingingBloc(
          clock: _clock,
          platformRepository: platform,
          snoozeAlarmUseCase: SnoozeAlarmUseCase(platform),
          startRelentlessRingingUseCase: StartRelentlessRingingUseCase(
            platform,
          ),
          emergencyOverrideUseCase: EmergencyOverrideUseCase(
            platform,
            group: ResolveMergedAlarmUseCase(native),
          ),
          completeAlarmUseCase: sl<CompleteAlarmUseCase>(),
        ),
      );
  }

  DueOccurrence due(
    Prayer prayer,
    DateTime at, [
    AlarmStrictness strictness = AlarmStrictness.strict,
  ]) => dueAt(prayer, at, strictness);

  /// Native code holds [occurrence] as due and says it rang.
  AlarmTrigger fire(DueOccurrence occurrence) {
    native.add(occurrence);
    return triggerOf(occurrence);
  }

  AlarmTrigger triggerOf(DueOccurrence o, {bool isDryRun = false}) =>
      AlarmTrigger(
        isDryRun: isDryRun,
        snoozeUsed: false,
        prayer: o.prayer,
        scheduledAt: o.scheduledAt,
        strictness: o.strictness,
      );

  Uri get location => router.routeInformationProvider.value.uri;

  String get path =>
      router.routerDelegate.currentConfiguration.last.matchedLocation;

  List<Prayer> get mergedOnScreen => <Prayer>[
    for (final DueOccurrence m in mergedOfLocation(location)) m.prayer,
  ];

  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> pump(WidgetTester tester, [String? initialLocation]) async {
    tester.view.physicalSize = const Size(400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    router = createAppRouter(
      initialLocation: initialLocation ?? AppRoutes.schedule,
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
    await settle(tester);
  }

  Future<void> ring(WidgetTester tester, AlarmTrigger trigger) async {
    await showOrDeferAlarm(router, trigger);
    await settle(tester);
  }

  Future<void> openChallenge(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.camera_alt_outlined));
    await settle(tester);
  }

  Future<void> passChallenge(WidgetTester tester) async {
    final BuildContext context = tester.element(find.byType(ChallengePage));
    (context.read<ChallengeCubit>() as _ScriptedChallenge).succeed();
    await settle(tester);
  }

  Future<void> holdEmergencyButton(WidgetTester tester) async {
    await tester.startGesture(
      tester.getCenter(find.text('Hold 60s for Emergency Override')),
    );
    await tester.pump();
    _clock.elapsed += const Duration(seconds: 61);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
  }

  /// The challenge screen leaves a camera timeout behind.
  Future<void> drain(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  }
}
