import 'dart:async';
import 'dart:math' as math;

import 'package:fajr_alarm/features/alarm_ringing/domain/entities/strictness_rules.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/ring_session_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/settle_finished_alarms_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/widgets/challenge_session_hold.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/widgets/configured_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_alarm_repository.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/router/early_challenge_route.dart';
import 'package:fajr_alarm/core/router/light_check_alarm_inbox.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_state_entity.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_status.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/complete_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_bloc.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_event.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/deferred_alarm_triggers.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/pages/alarm_ringing_page.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/pages/challenge_page.dart';
import 'package:fajr_alarm/features/onboarding/domain/entities/onboarding_state_entity.dart';
import 'package:fajr_alarm/features/onboarding/domain/repositories/onboarding_repository.dart';
import 'package:fajr_alarm/features/onboarding/presentation/bloc/onboarding_cubit.dart';
import 'package:fajr_alarm/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/reschedule_tomorrow_fajr_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_schedule_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/active_alarm_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/pages/home_page.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/thirty_day_schedule_sheet.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/consume_emergency_quota_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_alarm_completion_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/cubit/settings_cubit.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/pages/settings_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';

/// Canonical route paths for Fajr-Alarm.
abstract final class AppRoutes {
  static const String schedule = '/';
  static const String onboarding = '/onboarding';
  static const String alarmRinging = '/alarm-ringing';
  static const String challenge = '/challenge';
  static const String lightCheck = '/light-check';
  static const String settings = '/settings';
}

/// Lets code outside the widget tree (the home card's source) open a location.
class AlarmNavigator {
  void Function(String location)? go;
  void Function(String location)? push;
}

/// Location of the full challenge for an occurrence that is already active.
String challengeLocation(ActiveOccurrence active) =>
    '${AppRoutes.challenge}?dryRun=${active.isDryRun}'
    '&startedAt=${active.scheduledAt.millisecondsSinceEpoch}'
    '&prayer=${active.prayer.name}'
    '&strictness=${active.strictness.name}'
    '&scheduledAt=${active.scheduledAt.millisecondsSinceEpoch}';

/// Location that opens the ringing screen for [trigger]. Prayer, occurrence
/// and strictness travel in the query so completion ends the right alarm.
String alarmRingingLocation(
  AlarmTrigger trigger, {
  required int remainingOverrides,
}) {
  final int startedAtMs = DateTime.now().millisecondsSinceEpoch;
  final int? scheduledAtMs = trigger.scheduledAt?.millisecondsSinceEpoch;
  return '${AppRoutes.alarmRinging}?autoTrigger=true'
      '&dryRun=${trigger.isDryRun}'
      '&remainingOverrides=$remainingOverrides'
      '&startedAt=$startedAtMs'
      '&snoozeUsed=${trigger.snoozeUsed}'
      '&prayer=${trigger.prayer.name}'
      '&strictness=${trigger.strictness.name}'
      '${scheduledAtMs == null ? '' : '&scheduledAt=$scheduledAtMs'}';
}

Prayer _prayerParam(Uri uri) =>
    Prayer.values.asNameMap()[uri.queryParameters['prayer']] ?? Prayer.fajr;

AlarmStrictness _strictnessParam(Uri uri) =>
    AlarmStrictness.values.asNameMap()[uri.queryParameters['strictness']] ??
    AlarmStrictness.strict;

DateTime? _scheduledAtParam(Uri uri) {
  final int? ms = int.tryParse(uri.queryParameters['scheduledAt'] ?? '');
  return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
}

String _occurrenceQuery(Uri uri) {
  final String? scheduledAt = uri.queryParameters['scheduledAt'];
  return 'prayer=${_prayerParam(uri).name}'
      '&strictness=${_strictnessParam(uri).name}'
      '${scheduledAt == null ? '' : '&scheduledAt=$scheduledAt'}';
}

/// Opens the ringing screen for [trigger]. While one is already on screen, a
/// different alarm is kept for [locationAfterAlarm] instead.
void showOrDeferAlarm(GoRouter router, AlarmTrigger trigger) {
  if (sl.isRegistered<LightCheckAlarmInbox>() &&
      sl<LightCheckAlarmInbox>().offer(trigger)) {
    return;
  }
  final Uri current = router.routeInformationProvider.value.uri;
  if (current.path != AppRoutes.alarmRinging &&
      current.path != AppRoutes.challenge) {
    router.go(
      alarmRingingLocation(trigger, remainingOverrides: _remainingOverrides()),
    );
    return;
  }
  final AlarmTrigger onScreen = alarmOfLocation(current);
  if (isSameAlarm(onScreen, trigger)) {
    // The challenge can be opened without the ringing screen (home card), and
    // iOS silences its own strict alarm while the app is in front.
    if (current.path == AppRoutes.challenge && trigger.strictness.isStrict) {
      unawaited(_keepStrictRinging(trigger));
    }
    return;
  }
  if (!sl.isRegistered<DeferredAlarmTriggers>()) return;
  if (current.path == AppRoutes.alarmRinging &&
      !onScreen.strictness.isStrict &&
      trigger.strictness.isStrict &&
      !trigger.isDryRun) {
    sl<DeferredAlarmTriggers>().add(onScreen);
    router.go(
      alarmRingingLocation(trigger, remainingOverrides: _remainingOverrides()),
    );
    return;
  }
  sl<DeferredAlarmTriggers>().add(trigger);
}

Future<void> _keepStrictRinging(AlarmTrigger trigger) async {
  if (!sl.isRegistered<AlarmPlatformRepository>()) return;
  final AlarmPlatformRepository platform = sl<AlarmPlatformRepository>();
  await platform.startRinging(
    isDryRun: trigger.isDryRun,
    prayer: trigger.prayer,
    scheduledAt: trigger.scheduledAt,
    strictness: trigger.strictness,
  );
  await platform.enableScreenPinning();
}

int _remainingOverrides() => sl.isRegistered<SettingsCubit>()
    ? sl<SettingsCubit>().state.settings.remainingEmergencyQuota
    : 3;

/// The screen to show once an alarm ends: the next alarm that fired while it
/// rang, if any. [ended] is skipped because native code may still report it
/// as ringing while it shuts down.
Future<String> locationAfterAlarm({AlarmTrigger? ended}) async {
  // Drops kept triggers whose alarm has finished since they arrived.
  await _settleFinishedAlarms();
  final AlarmTrigger? next =
      (sl.isRegistered<DeferredAlarmTriggers>()
          ? sl<DeferredAlarmTriggers>().takeNext()
          : null) ??
      await _pendingNativeTrigger(ended);
  if (next == null) {
    return AppRoutes.schedule;
  }
  return alarmRingingLocation(next, remainingOverrides: _remainingOverrides());
}

Future<AlarmTrigger?> _pendingNativeTrigger(AlarmTrigger? ended) async {
  if (!sl.isRegistered<AlarmPlatformRepository>()) {
    return null;
  }
  final result = await sl<AlarmPlatformRepository>()
      .consumePendingAlarmTrigger();
  final AlarmTrigger? next = result.fold((_) => null, (trigger) => trigger);
  final bool isEnded =
      next != null &&
      ended != null &&
      next.scheduledAt != null &&
      ended.scheduledAt != null &&
      isSameAlarm(next, ended);
  return isEnded ? _pendingNativeTrigger(null) : next;
}

/// The occurrence a ringing or challenge location belongs to.
AlarmTrigger alarmOfLocation(Uri uri) => AlarmTrigger(
  isDryRun: uri.queryParameters['dryRun'] == 'true',
  snoozeUsed: false,
  prayer: _prayerParam(uri),
  scheduledAt: _scheduledAtParam(uri),
  strictness: _strictnessParam(uri),
);

/// Builds a fresh [GoRouter] configured with an onboarding gate on `/`.
GoRouter createAppRouter({
  OnboardingRepository? onboardingRepository,
  String initialLocation = AppRoutes.schedule,
}) {
  final GoRouter router = GoRouter(
    initialLocation: initialLocation,
    redirect: (BuildContext context, GoRouterState state) async {
      if (state.matchedLocation != AppRoutes.schedule) {
        return null;
      }
      final OnboardingRepository? repo =
          onboardingRepository ??
          (sl.isRegistered<OnboardingRepository>()
              ? sl<OnboardingRepository>()
              : null);
      if (repo == null) {
        return null;
      }
      final Either<Failure, OnboardingStateEntity> onboardingResult = await repo
          .getOnboardingState();
      final bool isCompleted = onboardingResult.fold(
        (_) => false,
        (OnboardingStateEntity entity) => entity.isCompleted,
      );
      return isCompleted ? null : AppRoutes.onboarding;
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.schedule,
        builder: (BuildContext context, GoRouterState state) =>
            BlocProvider<PrayerAlarmsCubit>(
              create: (_) => sl<PrayerAlarmsCubit>()..load(),
              child: Builder(
                builder: (BuildContext innerContext) => HomePage(
                  activeAlarms: sl<ActiveAlarmSource>(),
                  onOpenSettings: () async {
                    final PrayerAlarmsCubit alarms = innerContext
                        .read<PrayerAlarmsCubit>();
                    // Settings can change the location, which re-plans from
                    // the stored alarms.
                    await alarms.flush();
                    if (sl.isRegistered<SettingsCubit>()) {
                      unawaited(sl<SettingsCubit>().load());
                    }
                    if (!innerContext.mounted) return;
                    await innerContext.push(AppRoutes.settings);
                    if (innerContext.mounted) {
                      unawaited(alarms.load());
                    }
                  },
                ),
              ),
            ),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (BuildContext context, GoRouterState state) =>
            BlocProvider<OnboardingCubit>(
              create: (_) => sl<OnboardingCubit>()..loadOnboarding(),
              child: OnboardingPage(
                onCompleted: () => context.go(AppRoutes.schedule),
              ),
            ),
      ),
      GoRoute(
        path: AppRoutes.alarmRinging,
        builder: (BuildContext context, GoRouterState state) {
          final bool isDryRun = state.uri.queryParameters['dryRun'] == 'true';
          final bool autoTrigger =
              state.uri.queryParameters['autoTrigger'] == 'true';
          final bool snoozeUsed =
              state.uri.queryParameters['snoozeUsed'] == 'true';
          final int remainingOverrides =
              int.tryParse(
                state.uri.queryParameters['remainingOverrides'] ?? '',
              ) ??
              3;
          final int startedAtMs =
              int.tryParse(state.uri.queryParameters['startedAt'] ?? '') ??
              DateTime.now().millisecondsSinceEpoch;

          return BlocProvider<AlarmRingingBloc>(
            key: ValueKey<String>(state.uri.toString()),
            create: (_) {
              final AlarmRingingBloc bloc = sl<AlarmRingingBloc>();
              if (autoTrigger) {
                bloc.add(
                  AlarmRingingEvent.alarmTriggered(
                    scheduledAt: _scheduledAtParam(state.uri),
                    prayer: _prayerParam(state.uri),
                    strictness: _strictnessParam(state.uri),
                    isDryRun: isDryRun,
                    snoozeUsed: snoozeUsed,
                    remainingEmergencyOverrides: remainingOverrides,
                  ),
                );
              }
              return bloc;
            },
            child: AlarmRingingPage(
              onDismissed: () async {
                await _settleFinishedAlarms();
                final String next = await locationAfterAlarm(
                  ended: alarmOfLocation(state.uri),
                );
                if (context.mounted) {
                  context.go(next);
                }
              },
              onStartChallenge: () => context.go(
                '${AppRoutes.challenge}?dryRun=$isDryRun&startedAt=$startedAtMs'
                '&${_occurrenceQuery(state.uri)}',
              ),
              onStartLightCheck: (AlarmRingingBloc bloc) => context.push(
                '${AppRoutes.lightCheck}?dryRun=$isDryRun'
                '&startedAt=$startedAtMs&${_occurrenceQuery(state.uri)}',
                extra: bloc,
              ),
              onEmergencyCompleted: () async {
                await finalizeEmergencyOverride(
                  isDryRun: isDryRun,
                  prayer: _prayerParam(state.uri),
                  scheduledAt: _scheduledAtParam(state.uri),
                );
                final String next = await locationAfterAlarm(
                  ended: alarmOfLocation(state.uri),
                );
                if (context.mounted) {
                  context.go(next);
                }
              },
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.challenge,
        builder: (BuildContext context, GoRouterState state) {
          final bool isDryRun = state.uri.queryParameters['dryRun'] == 'true';
          final int? startedAtMs = int.tryParse(
            state.uri.queryParameters['startedAt'] ?? '',
          );
          final DateTime? startedAt = startedAtMs != null
              ? DateTime.fromMillisecondsSinceEpoch(startedAtMs)
              : null;

          final Widget challenge = ConfiguredChallenge(
            createCubit: () => sl<ChallengeCubit>(),
            prayer: _prayerParam(state.uri),
            alarms: sl.isRegistered<PrayerAlarmRepository>()
                ? sl<PrayerAlarmRepository>()
                : null,
            child: Builder(
              builder: (BuildContext challengeContext) => ChallengePage(
                onChallengeCompleted: () async {
                  await finalizeChallengeCompletion(
                    isDryRun: isDryRun,
                    startedAt: startedAt,
                    prayer: _prayerParam(state.uri),
                    scheduledAt: _scheduledAtParam(state.uri),
                    strictness: _strictnessParam(state.uri),
                    method: completionMethodOf(
                      challengeContext.read<ChallengeCubit>().state.mode,
                    ),
                  );
                  final String next = await locationAfterAlarm(
                    ended: alarmOfLocation(state.uri),
                  );
                  if (context.mounted) {
                    context.go(next);
                  }
                },
              ),
            ),
          );
          final DateTime? scheduledAt = _scheduledAtParam(state.uri);
          if (_strictnessParam(state.uri) != AlarmStrictness.medium ||
              scheduledAt == null ||
              !sl.isRegistered<RingSessionRepository>()) {
            return challenge;
          }
          return ChallengeSessionHold(
            sessions: sl<RingSessionRepository>(),
            prayer: _prayerParam(state.uri),
            scheduledAt: scheduledAt,
            child: challenge,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.lightCheck,
        builder: (BuildContext context, GoRouterState state) => EarlyChallenge(
          location: state.uri,
          ringingScreen: switch (state.extra) {
            final AlarmRingingBloc bloc => bloc,
            _ => null,
          },
        ),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (BuildContext context, GoRouterState state) => SettingsPage(
          onOpenSchedule: (BuildContext pageContext) => unawaited(
            showThirtyDayScheduleSheet(
              pageContext,
              createCubit: () => sl<PrayerScheduleCubit>(),
            ),
          ),
        ),
      ),
    ],
  );
  if (sl.isRegistered<AlarmNavigator>()) {
    sl<AlarmNavigator>()
      ..go = router.go
      ..push = (String location) => unawaited(router.push<void>(location));
  }
  return router;
}

/// Stops ringing/pinning and ends the one alarm that rang, updates streak
/// KPIs, and re-syncs the upcoming alarms of every prayer.
Future<void> finalizeChallengeCompletion({
  required bool isDryRun,
  DateTime? startedAt,
  Prayer prayer = Prayer.fajr,
  DateTime? scheduledAt,
  AlarmStrictness strictness = AlarmStrictness.strict,
  CompletionMethod? method,
}) async {
  final DateTime now = DateTime.now();
  // A medium alarm may already have been missed while the challenge was open.
  await _settleFinishedAlarms();
  if (sl.isRegistered<CompleteAlarmUseCase>()) {
    await sl<CompleteAlarmUseCase>()(
      AlarmStateEntity(
        status: AlarmStatus.challengeActive,
        isDryRun: isDryRun,
        prayer: prayer,
        scheduledAt: scheduledAt,
        strictness: strictness,
      ),
    );
  }
  final int elapsedSeconds = startedAt != null
      ? math.max(0, now.difference(startedAt).inSeconds)
      : 0;
  if (sl.isRegistered<RecordAlarmCompletionUseCase>()) {
    await sl<RecordAlarmCompletionUseCase>()(
      timeToWakeSeconds: elapsedSeconds,
      isDryRun: isDryRun,
      completed: true,
      completedAt: now,
      prayerId: prayer.name,
      method: method,
    );
  }
  // A recorded miss is final, whenever it was settled.
  final bool isMissed =
      scheduledAt != null &&
      sl.isRegistered<SettleFinishedAlarmsUseCase>() &&
      sl<SettleFinishedAlarmsUseCase>().wasFinished(prayer, scheduledAt);
  if (!isDryRun && !isMissed) {
    await _recordOutcome(
      prayer,
      scheduledAt,
      AlarmOutcome.completed,
      now,
      method: method,
    );
  }
  if (sl.isRegistered<RescheduleTomorrowFajrUseCase>()) {
    await sl<RescheduleTomorrowFajrUseCase>()(completedAt: now);
  }
  if (sl.isRegistered<SettingsCubit>()) {
    sl<SettingsCubit>().clearActiveDryRun();
    await sl<SettingsCubit>().load();
  }
}

/// Consumes monthly emergency quota, records incomplete wake, and reschedules tomorrow.
Future<void> finalizeEmergencyOverride({
  required bool isDryRun,
  Prayer prayer = Prayer.fajr,
  DateTime? scheduledAt,
}) async {
  final DateTime now = DateTime.now();
  if (!isDryRun && sl.isRegistered<ConsumeEmergencyQuotaUseCase>()) {
    await sl<ConsumeEmergencyQuotaUseCase>()(now: now);
  }
  if (!isDryRun && sl.isRegistered<RecordAlarmCompletionUseCase>()) {
    await sl<RecordAlarmCompletionUseCase>()(
      timeToWakeSeconds: 0,
      isDryRun: false,
      completed: false,
      completedAt: now,
      prayerId: prayer.name,
    );
  }
  if (!isDryRun) {
    await _recordOutcome(prayer, scheduledAt, AlarmOutcome.overridden, now);
  }
  if (sl.isRegistered<RescheduleTomorrowFajrUseCase>()) {
    await sl<RescheduleTomorrowFajrUseCase>()(completedAt: now);
  }
  if (sl.isRegistered<SettingsCubit>()) {
    sl<SettingsCubit>().clearActiveDryRun();
    await sl<SettingsCubit>().load();
  }
}

Future<void> _settleFinishedAlarms() async {
  if (sl.isRegistered<SettleFinishedAlarmsUseCase>()) {
    await sl<SettleFinishedAlarmsUseCase>()();
  }
}

Future<void> _recordOutcome(
  Prayer prayer,
  DateTime? scheduledAt,
  AlarmOutcome outcome,
  DateTime at, {
  CompletionMethod? method,
}) async {
  if (scheduledAt == null || !sl.isRegistered<AlarmOutcomeRecorder>()) {
    return;
  }
  await sl<AlarmOutcomeRecorder>().record(
    prayer: prayer,
    scheduledAt: scheduledAt,
    outcome: outcome,
    at: at,
    method: method,
  );
}
