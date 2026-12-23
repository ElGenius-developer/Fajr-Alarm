import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';

/// Reads the trigger map native code sends. Unknown or missing prayer and
/// strictness fall back to Fajr/strict, the only alarm v1.0 could ring.
AlarmTrigger parseAlarmTrigger(Map<Object?, Object?> payload) {
  final Object? at = payload['scheduledAtEpochMillis'];
  return AlarmTrigger(
    isDryRun: payload['isDryRun'] as bool? ?? false,
    snoozeUsed: payload['snoozeUsed'] as bool? ?? false,
    prayer: Prayer.values.asNameMap()[payload['prayer']] ?? Prayer.fajr,
    // iOS sends 0 when it no longer knows which occurrence rang.
    scheduledAt: at is num && at > 0
        ? DateTime.fromMillisecondsSinceEpoch(at.toInt())
        : null,
    strictness:
        AlarmStrictness.values.asNameMap()[payload['strictness']] ??
        AlarmStrictness.strict,
  );
}
