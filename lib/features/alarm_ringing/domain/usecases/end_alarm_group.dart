import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_state_entity.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';

/// Ends the occurrence of [state] and every member whose time came. Members go
/// first: ending the lead makes native code forget them.
Future<void> endAlarmGroup(
  AlarmPlatformRepository platform,
  AlarmStateEntity state, {
  required DateTime now,
}) async {
  for (final DueOccurrence member in state.merged) {
    if (member.scheduledAt.isAfter(now)) continue;
    await platform.endActiveAlarm(
      prayer: member.prayer,
      scheduledAt: member.scheduledAt,
      isDryRun: false,
    );
  }
  await platform.endActiveAlarm(
    prayer: state.prayer,
    scheduledAt: state.scheduledAt,
    isDryRun: state.isDryRun,
  );
}
