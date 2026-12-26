import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/finished_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';

DateTime? _time(Object? millis) => millis is num && millis > 0
    ? DateTime.fromMillisecondsSinceEpoch(millis.toInt())
    : null;

/// Null when the map does not name a prayer, a time and a known state.
ActiveOccurrence? parseActiveAlarm(Map<Object?, Object?> payload) {
  final Prayer? prayer = Prayer.values.asNameMap()[payload['prayer']];
  final DateTime? scheduledAt = _time(payload['scheduledAtEpochMillis']);
  final ActiveAlarmState? state = ActiveAlarmState.values
      .asNameMap()[payload['state']];
  if (prayer == null || scheduledAt == null || state == null) {
    return null;
  }
  return ActiveOccurrence(
    prayer: prayer,
    scheduledAt: scheduledAt,
    strictness:
        AlarmStrictness.values.asNameMap()[payload['strictness']] ??
        AlarmStrictness.strict,
    state: state,
    nextRingAt: _time(payload['nextRingAtEpochMillis']),
    ringsUsed: (payload['ringsUsed'] as num?)?.toInt() ?? 1,
    isDryRun: payload['isDryRun'] as bool? ?? false,
    snoozeUsed: payload['snoozeUsed'] as bool? ?? false,
    merged: _parseMerged(payload['merged']),
  );
}

List<DueOccurrence> _parseMerged(Object? raw) => <DueOccurrence>[
  if (raw is List<Object?>)
    for (final Object? entry in raw)
      if (entry is Map<Object?, Object?>) ?_parseMember(entry),
];

DueOccurrence? _parseMember(Map<Object?, Object?> payload) {
  final Prayer? prayer = Prayer.values.asNameMap()[payload['prayer']];
  final DateTime? scheduledAt = _time(payload['scheduledAtEpochMillis']);
  if (prayer == null || scheduledAt == null) {
    return null;
  }
  return DueOccurrence(
    prayer: prayer,
    scheduledAt: scheduledAt,
    strictness:
        AlarmStrictness.values.asNameMap()[payload['strictness']] ??
        AlarmStrictness.strict,
  );
}

FinishedAlarm? parseFinishedAlarm(Map<Object?, Object?> payload) {
  final Prayer? prayer = Prayer.values.asNameMap()[payload['prayer']];
  final DateTime? scheduledAt = _time(payload['scheduledAtEpochMillis']);
  final DateTime? at = _time(payload['atEpochMillis']);
  final AlarmOutcome? outcome = AlarmOutcome.values
      .asNameMap()[payload['outcome']];
  if (prayer == null || scheduledAt == null || at == null || outcome == null) {
    return null;
  }
  return FinishedAlarm(
    prayer: prayer,
    scheduledAt: scheduledAt,
    outcome: outcome,
    at: at,
  );
}
