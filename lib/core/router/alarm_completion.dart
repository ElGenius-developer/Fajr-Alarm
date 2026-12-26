import 'dart:math' as math;

import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/router/alarm_arrival.dart';
import 'package:fajr_alarm/core/router/alarm_locations.dart';
import 'package:fajr_alarm/core/router/alarm_merger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_state_entity.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_status.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/complete_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/resolve_merged_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/settle_finished_alarms_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/deferred_alarm_triggers.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/reschedule_tomorrow_fajr_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/consume_emergency_quota_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_alarm_completion_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/cubit/settings_cubit.dart';

const int _maxStaleTriggers = 24;

/// Stops ringing/pinning and ends the alarms that rang (the lead and whatever
/// is merged into it), updates streak KPIs, and re-syncs the upcoming alarms.
/// Returns what was ended.
Future<AlarmTrigger> finalizeChallengeCompletion({
  required bool isDryRun,
  DateTime? startedAt,
  Prayer prayer = Prayer.fajr,
  DateTime? scheduledAt,
  AlarmStrictness strictness = AlarmStrictness.strict,
  CompletionMethod? method,
  List<DueOccurrence> merged = const <DueOccurrence>[],
}) async {
  final DateTime now = DateTime.now();
  // A medium alarm may already have been missed while the challenge was open.
  await settleFinishedAlarms();
  final AlarmTrigger group = await _withHeldMembers(
    AlarmTrigger(
      isDryRun: isDryRun,
      snoozeUsed: false,
      prayer: prayer,
      scheduledAt: scheduledAt,
      strictness: strictness,
      merged: merged,
    ),
    now,
  );
  if (sl.isRegistered<CompleteAlarmUseCase>()) {
    await sl<CompleteAlarmUseCase>()(
      AlarmStateEntity(
        status: AlarmStatus.challengeActive,
        isDryRun: isDryRun,
        prayer: prayer,
        scheduledAt: scheduledAt,
        strictness: strictness,
        merged: group.merged,
      ),
    );
  }
  await _recordStreak(
    group,
    now,
    completed: true,
    timeToWakeSeconds: startedAt != null
        ? math.max(0, now.difference(startedAt).inSeconds)
        : 0,
    method: method,
  );
  if (!isDryRun) {
    await _recordOutcomes(group, AlarmOutcome.completed, now, method: method);
  }
  await _wrapUp(group, now);
  return group;
}

/// Consumes one monthly emergency override, records an incomplete wake for
/// every alarm that rang, and reschedules tomorrow. The alarms themselves are
/// already ended by the ringing screen.
Future<AlarmTrigger> finalizeEmergencyOverride({
  required bool isDryRun,
  Prayer prayer = Prayer.fajr,
  DateTime? scheduledAt,
  List<DueOccurrence> merged = const <DueOccurrence>[],
}) async {
  final DateTime now = DateTime.now();
  final AlarmTrigger group = AlarmTrigger(
    isDryRun: isDryRun,
    snoozeUsed: false,
    prayer: prayer,
    scheduledAt: scheduledAt,
    merged: _due(merged, now),
  );
  if (!isDryRun && sl.isRegistered<ConsumeEmergencyQuotaUseCase>()) {
    await sl<ConsumeEmergencyQuotaUseCase>()(now: now);
  }
  if (!isDryRun) {
    await _recordStreak(group, now, completed: false, timeToWakeSeconds: 0);
    await _recordOutcomes(group, AlarmOutcome.overridden, now);
  }
  await _wrapUp(group, now);
  return group;
}

/// The screen to show once an alarm ends: the next alarm that fired while it
/// rang, if any. [ended] is skipped because native code may still report it
/// as ringing while it shuts down.
Future<String> locationAfterAlarm({AlarmTrigger? ended}) async {
  // Drops kept triggers whose alarm has finished since they arrived.
  await settleFinishedAlarms();
  final AlarmTrigger? next =
      await _nextWaiting(ended) ?? await _pendingNativeTrigger(ended);
  if (next == null) {
    return AppRoutes.schedule;
  }
  final AlarmTrigger group =
      await alarmMerger?.merge(next, ended: ended) ?? next;
  final AlarmTrigger shown = group.covers(next) ? group : next;
  _stopWaiting(shown);
  return alarmRingingLocation(shown, remainingOverrides: remainingOverrides());
}

Future<void> settleFinishedAlarms() async {
  if (sl.isRegistered<SettleFinishedAlarmsUseCase>()) {
    await sl<SettleFinishedAlarmsUseCase>()();
  }
}

/// The next kept alarm that has neither ended nor stopped being due.
Future<AlarmTrigger?> _nextWaiting(AlarmTrigger? ended) async {
  if (!sl.isRegistered<DeferredAlarmTriggers>()) return null;
  final DeferredAlarmTriggers waiting = sl<DeferredAlarmTriggers>();
  for (
    AlarmTrigger? next = waiting.takeNext();
    next != null;
    next = waiting.takeNext()
  ) {
    if (ended?.covers(next) ?? false) continue;
    if (next.isDryRun || (await alarmMerger?.alarms.mayBeDue(next) ?? true)) {
      return next;
    }
  }
  return null;
}

/// Nothing of [group] is shown again on its own.
void _stopWaiting(AlarmTrigger group) {
  if (group.isDryRun || !sl.isRegistered<DeferredAlarmTriggers>()) return;
  final DueOccurrence? lead = group.occurrence;
  for (final DueOccurrence o in <DueOccurrence>[?lead, ...group.merged]) {
    sl<DeferredAlarmTriggers>().removeFinished(o.prayer, o.scheduledAt);
  }
}

Future<AlarmTrigger?> _pendingNativeTrigger(AlarmTrigger? ended) async {
  if (!sl.isRegistered<AlarmPlatformRepository>()) {
    return null;
  }
  // Bounded, so a queue that does not drain cannot hang the app.
  for (int skipped = 0; skipped < _maxStaleTriggers; skipped++) {
    final result = await sl<AlarmPlatformRepository>()
        .consumePendingAlarmTrigger();
    final AlarmTrigger? next = result.fold((_) => null, (trigger) => trigger);
    final bool isEnded =
        next != null &&
        next.scheduledAt != null &&
        ended?.scheduledAt != null &&
        ended!.covers(next);
    if (!isEnded) return next;
  }
  return null;
}

/// [group] plus the members native code holds under it: an open challenge
/// takes alarms in without its location changing.
Future<AlarmTrigger> _withHeldMembers(AlarmTrigger group, DateTime now) async {
  final DueOccurrence? lead = group.occurrence;
  final ResolveMergedAlarmUseCase? alarms = group.isDryRun
      ? null
      : alarmMerger?.alarms;
  List<DueOccurrence> held = const <DueOccurrence>[];
  if (lead != null && alarms != null) {
    await alarms.claimLead(lead);
    held = await alarms.membersOf(lead);
  }
  return group.withMerged(
    _due(<DueOccurrence>[
      ...group.merged,
      for (final DueOccurrence m in held)
        if (!group.merged.any(m.isSameOccurrence)) m,
    ], now),
  );
}

List<DueOccurrence> _due(List<DueOccurrence> members, DateTime now) =>
    <DueOccurrence>[
      for (final DueOccurrence m in members)
        if (!m.scheduledAt.isAfter(now)) m,
    ];

/// Records one result for the whole group. Only Fajr counts for the streak, so
/// it speaks for a group that has it.
Future<void> _recordStreak(
  AlarmTrigger group,
  DateTime now, {
  required bool completed,
  required int timeToWakeSeconds,
  CompletionMethod? method,
}) async {
  if (!sl.isRegistered<RecordAlarmCompletionUseCase>()) return;
  final bool hasFajr = group.merged.any(
    (DueOccurrence m) => m.prayer == Prayer.fajr,
  );
  await sl<RecordAlarmCompletionUseCase>()(
    timeToWakeSeconds: timeToWakeSeconds,
    isDryRun: group.isDryRun,
    completed: completed,
    completedAt: now,
    prayerId: (hasFajr ? Prayer.fajr : group.prayer).name,
    method: method,
  );
}

Future<void> _recordOutcomes(
  AlarmTrigger group,
  AlarmOutcome outcome,
  DateTime at, {
  CompletionMethod? method,
}) async {
  if (!sl.isRegistered<AlarmOutcomeRecorder>()) return;
  final SettleFinishedAlarmsUseCase? finished =
      sl.isRegistered<SettleFinishedAlarmsUseCase>()
      ? sl<SettleFinishedAlarmsUseCase>()
      : null;
  final DateTime? leadAt = group.scheduledAt;
  for (final (Prayer prayer, DateTime scheduledAt) in <(Prayer, DateTime)>[
    if (leadAt != null) (group.prayer, leadAt),
    for (final DueOccurrence m in group.merged) (m.prayer, m.scheduledAt),
  ]) {
    // A recorded miss is final, whenever it was settled.
    if (finished?.wasFinished(prayer, scheduledAt) ?? false) continue;
    await sl<AlarmOutcomeRecorder>().record(
      prayer: prayer,
      scheduledAt: scheduledAt,
      outcome: outcome,
      at: at,
      method: method,
    );
  }
}

Future<void> _wrapUp(AlarmTrigger group, DateTime now) async {
  if (!group.isDryRun) alarmMerger?.lastEnded = group;
  _stopWaiting(group);
  if (sl.isRegistered<RescheduleTomorrowFajrUseCase>()) {
    await sl<RescheduleTomorrowFajrUseCase>()(completedAt: now);
  }
  if (sl.isRegistered<SettingsCubit>()) {
    sl<SettingsCubit>().clearActiveDryRun();
    await sl<SettingsCubit>().load();
  }
}
