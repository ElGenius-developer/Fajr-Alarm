import 'dart:async';

import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/ring_session_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/widgets/challenge_session_hold.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/widgets/configured_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_alarm_repository.dart';
import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/router/early_challenge_route.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_bloc.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_event.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/pages/alarm_ringing_page.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/pages/challenge_page.dart';
import 'package:fajr_alarm/features/onboarding/domain/entities/onboarding_state_entity.dart';
import 'package:fajr_alarm/features/onboarding/domain/repositories/onboarding_repository.dart';
import 'package:fajr_alarm/features/onboarding/presentation/bloc/onboarding_cubit.dart';
import 'package:fajr_alarm/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_schedule_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/active_alarm_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/pages/home_page.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/thirty_day_schedule_sheet.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/cubit/settings_cubit.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/pages/settings_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';
import 'package:go_router/go_router.dart';
import 'package:fajr_alarm/core/router/alarm_completion.dart';
import 'package:fajr_alarm/core/router/alarm_locations.dart';
import 'package:fajr_alarm/core/router/alarm_merger.dart';

export 'package:fajr_alarm/core/router/alarm_arrival.dart'
    show showDueAlarms, showOrDeferAlarm;
export 'package:fajr_alarm/core/router/alarm_completion.dart';
export 'package:fajr_alarm/core/router/alarm_locations.dart';

/// Lets code outside the widget tree (the home card's source) open a location.
class AlarmNavigator {
  void Function(String location)? go;
  void Function(String location)? push;
}

/// Keeps the alarm of an open challenge the lead of its group, and a medium one
/// silent.
Widget _whileOpen(Uri location, Widget challenge) {
  final AlarmTrigger alarm = alarmOfLocation(location);
  final DueOccurrence? open = alarm.occurrence;
  if (open == null) return challenge;
  final AlarmMerger? merger = alarm.isDryRun ? null : alarmMerger;
  final RingSessionRepository? sessions =
      alarm.strictness == AlarmStrictness.medium &&
          sl.isRegistered<RingSessionRepository>()
      ? sl<RingSessionRepository>()
      : null;
  if (merger == null && sessions == null) return challenge;
  return ChallengeSessionHold(
    sessions: sessions,
    claimLead: merger == null ? null : () => merger.claimLead(open),
    prayer: open.prayer,
    scheduledAt: open.scheduledAt,
    child: challenge,
  );
}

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
                    scheduledAt: scheduledAtOfLocation(state.uri),
                    prayer: prayerOfLocation(state.uri),
                    strictness: strictnessOfLocation(state.uri),
                    merged: mergedOfLocation(state.uri),
                    isDryRun: isDryRun,
                    snoozeUsed: snoozeUsed,
                    remainingEmergencyOverrides: remainingOverrides,
                  ),
                );
              }
              return bloc;
            },
            child: AlarmRingingPage(
              onDismissed: () => inAlarmOrder(() async {
                final String next = await locationAfterAlarm(
                  ended: alarmOfLocation(state.uri),
                );
                if (context.mounted) {
                  context.go(next);
                }
              }),
              onStartChallenge: () => context.go(
                '${AppRoutes.challenge}?dryRun=$isDryRun&startedAt=$startedAtMs'
                '&${occurrenceQuery(state.uri)}',
              ),
              onStartLightCheck: (AlarmRingingBloc bloc) => context.push(
                '${AppRoutes.lightCheck}?dryRun=$isDryRun'
                '&startedAt=$startedAtMs&${occurrenceQuery(state.uri)}',
                extra: bloc,
              ),
              onEmergencyCompleted: (ringing) => inAlarmOrder(() async {
                final AlarmTrigger ended = await finalizeEmergencyOverride(
                  isDryRun: isDryRun,
                  prayer: prayerOfLocation(state.uri),
                  scheduledAt: scheduledAtOfLocation(state.uri),
                  merged: ringing.merged,
                );
                final String next = await locationAfterAlarm(ended: ended);
                if (context.mounted) {
                  context.go(next);
                }
              }),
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
            prayer: prayerOfLocation(state.uri),
            alarms: sl.isRegistered<PrayerAlarmRepository>()
                ? sl<PrayerAlarmRepository>()
                : null,
            child: Builder(
              builder: (BuildContext challengeContext) => ChallengePage(
                onChallengeCompleted: () {
                  final CompletionMethod method = completionMethodOf(
                    challengeContext.read<ChallengeCubit>().state.mode,
                  );
                  unawaited(
                    inAlarmOrder(() async {
                      final AlarmTrigger ended =
                          await finalizeChallengeCompletion(
                            isDryRun: isDryRun,
                            startedAt: startedAt,
                            prayer: prayerOfLocation(state.uri),
                            scheduledAt: scheduledAtOfLocation(state.uri),
                            strictness: strictnessOfLocation(state.uri),
                            merged: mergedOfLocation(state.uri),
                            method: method,
                          );
                      final String next = await locationAfterAlarm(
                        ended: ended,
                      );
                      if (context.mounted) {
                        context.go(next);
                      }
                    }),
                  );
                },
              ),
            ),
          );
          return _whileOpen(state.uri, challenge);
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
