import 'dart:async';

import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/router/alarm_locations.dart';
import 'package:fajr_alarm/core/router/alarm_merger.dart';
import 'package:fajr_alarm/core/router/light_check_alarm_inbox.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/strictness_rules.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/rules/merge_rules.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/deferred_alarm_triggers.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/cubit/settings_cubit.dart';
import 'package:go_router/go_router.dart';

/// Shows [trigger]: merged with the alarms already due, or, when a challenge it
/// outranks is open, kept for [locationAfterAlarm].
Future<void> showOrDeferAlarm(GoRouter router, AlarmTrigger trigger) async {
  if (_offerToLightCheck(trigger)) return;
  final AlarmMerger? merger = alarmMerger;
  if (merger == null || trigger.isDryRun) {
    _showOrDeferAlone(router, trigger);
    return;
  }
  await merger.inOrder(() => _mergeAndShow(router, merger, trigger));
}

/// Merges alarms that are due side by side, for when the app comes to the front
/// without a trigger. Returns whether it did.
Future<bool> showDueAlarms(GoRouter router) async {
  final AlarmMerger? merger = alarmMerger;
  if (merger == null || _isLightCheckOpen()) return false;
  final List<DueOccurrence> due = await merger.alarms.unmerged();
  if (due.length < 2) return false;
  final Uri current = _location(router);
  final AlarmTrigger? onScreen = _isAlarmScreen(current)
      ? alarmOfLocation(current)
      : null;
  // The one to arrive is the strongest that is not on screen already.
  final List<DueOccurrence> others = due
      .where((o) => onScreen == null || !isSameAlarm(onScreen, _triggerOf(o)))
      .toList();
  if (others.isEmpty) return false;
  await showOrDeferAlarm(router, _triggerOf(leadOf(others)));
  return true;
}

AlarmTrigger _triggerOf(DueOccurrence occurrence) => AlarmTrigger(
  isDryRun: false,
  snoozeUsed: false,
  prayer: occurrence.prayer,
  scheduledAt: occurrence.scheduledAt,
  strictness: occurrence.strictness,
);

Future<void> _mergeAndShow(
  GoRouter router,
  AlarmMerger merger,
  AlarmTrigger trigger,
) async {
  if (_offerToLightCheck(trigger)) return;
  if (await merger.hasEnded(trigger)) return;
  final Uri before = _location(router);
  final AlarmTrigger? onScreen = _isAlarmScreen(before)
      ? alarmOfLocation(before)
      : null;
  final bool isChallenge = before.path == AppRoutes.challenge;
  // Without its time an open challenge cannot be told apart from a new lead.
  if (onScreen != null &&
      (onScreen.isDryRun || isChallenge && onScreen.occurrence == null)) {
    _showOrDeferAlone(router, trigger);
    return;
  }
  final AlarmTrigger group = await merger.merge(
    trigger,
    openChallenge: isChallenge ? onScreen?.occurrence : null,
  );
  if (_offerToLightCheck(trigger)) return;
  _showGroup(router, trigger, group);
}

void _showGroup(GoRouter router, AlarmTrigger arriving, AlarmTrigger group) {
  final Uri current = _location(router);
  if (!_isAlarmScreen(current)) {
    _go(router, group);
    return;
  }
  final AlarmTrigger onScreen = alarmOfLocation(current);
  if (!group.covers(onScreen)) {
    _showOrDeferAlone(router, group);
  } else if (!isSameAlarm(group, onScreen)) {
    _go(router, group);
  } else if (current.path == AppRoutes.alarmRinging) {
    _ringAgainIfGrown(router, current, group);
  } else if (isSameAlarm(arriving, onScreen)) {
    _keepRingingBehindChallenge(arriving);
  }
  if (!group.covers(arriving)) _showOrDeferAlone(router, arriving);
}

/// Rebuilds the ringing screen, so it rings now, only when a member joined it.
void _ringAgainIfGrown(GoRouter router, Uri current, AlarmTrigger group) {
  final AlarmTrigger onScreen = alarmOfLocation(current);
  final List<DueOccurrence> joined = <DueOccurrence>[
    for (final DueOccurrence m in group.merged)
      if (!onScreen.merged.any(m.isSameOccurrence)) m,
  ];
  if (joined.isEmpty) return;
  _go(
    router,
    group.withMerged(<DueOccurrence>[
      ...onScreen.merged,
      ...joined,
    ], snoozeUsed: group.snoozeUsed || onScreen.snoozeUsed),
    startedAtMs: int.tryParse(current.queryParameters['startedAt'] ?? ''),
  );
}

/// What happens to an alarm that does not merge with the screen that is open.
void _showOrDeferAlone(GoRouter router, AlarmTrigger trigger) {
  final Uri current = _location(router);
  if (!_isAlarmScreen(current)) {
    _go(router, trigger);
    return;
  }
  final AlarmTrigger onScreen = alarmOfLocation(current);
  if (isSameAlarm(onScreen, trigger)) {
    if (current.path == AppRoutes.challenge) {
      _keepRingingBehindChallenge(trigger);
    }
    return;
  }
  if (!sl.isRegistered<DeferredAlarmTriggers>()) return;
  if (current.path == AppRoutes.alarmRinging &&
      !onScreen.strictness.isStrict &&
      trigger.strictness.isStrict &&
      !trigger.isDryRun) {
    sl<DeferredAlarmTriggers>().add(onScreen);
    _go(router, trigger);
    return;
  }
  sl<DeferredAlarmTriggers>().add(trigger);
}

/// The challenge can be opened without the ringing screen (home card), and iOS
/// silences its own strict alarm while the app is in front.
void _keepRingingBehindChallenge(AlarmTrigger trigger) {
  if (!trigger.strictness.isStrict) return;
  if (!sl.isRegistered<AlarmPlatformRepository>()) return;
  final AlarmPlatformRepository platform = sl<AlarmPlatformRepository>();
  unawaited(() async {
    await platform.startRinging(
      isDryRun: trigger.isDryRun,
      prayer: trigger.prayer,
      scheduledAt: trigger.scheduledAt,
      strictness: trigger.strictness,
    );
    await platform.enableScreenPinning();
  }());
}

void _go(GoRouter router, AlarmTrigger trigger, {int? startedAtMs}) =>
    router.go(
      alarmRingingLocation(
        trigger,
        remainingOverrides: remainingOverrides(),
        startedAtMs: startedAtMs,
      ),
    );

Uri _location(GoRouter router) => router.routeInformationProvider.value.uri;

bool _isAlarmScreen(Uri uri) =>
    uri.path == AppRoutes.alarmRinging || uri.path == AppRoutes.challenge;

bool _isLightCheckOpen() =>
    sl.isRegistered<LightCheckAlarmInbox>() &&
    sl<LightCheckAlarmInbox>().isOpen;

bool _offerToLightCheck(AlarmTrigger trigger) =>
    sl.isRegistered<LightCheckAlarmInbox>() &&
    sl<LightCheckAlarmInbox>().offer(trigger);

int remainingOverrides() => sl.isRegistered<SettingsCubit>()
    ? sl<SettingsCubit>().state.settings.remainingEmergencyQuota
    : 3;
