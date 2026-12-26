import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';

/// Canonical route paths for Fajr-Alarm.
abstract final class AppRoutes {
  static const String schedule = '/';
  static const String onboarding = '/onboarding';
  static const String alarmRinging = '/alarm-ringing';
  static const String challenge = '/challenge';
  static const String lightCheck = '/light-check';
  static const String settings = '/settings';
}

/// Location of the full challenge for an occurrence that is already active.
String challengeLocation(ActiveOccurrence active) =>
    '${AppRoutes.challenge}?dryRun=${active.isDryRun}'
    '&startedAt=${active.scheduledAt.millisecondsSinceEpoch}'
    '&prayer=${active.prayer.name}'
    '&strictness=${active.strictness.name}'
    '&scheduledAt=${active.scheduledAt.millisecondsSinceEpoch}'
    '${mergedQuery(active.merged)}';

/// Location that opens the ringing screen for [trigger]. Prayer, occurrence,
/// strictness and merged alarms travel in the query so completion ends the
/// right ones.
String alarmRingingLocation(
  AlarmTrigger trigger, {
  required int remainingOverrides,
  int? startedAtMs,
}) {
  final int startedAt = startedAtMs ?? DateTime.now().millisecondsSinceEpoch;
  final int? scheduledAtMs = trigger.scheduledAt?.millisecondsSinceEpoch;
  return '${AppRoutes.alarmRinging}?autoTrigger=true'
      '&dryRun=${trigger.isDryRun}'
      '&remainingOverrides=$remainingOverrides'
      '&startedAt=$startedAt'
      '&snoozeUsed=${trigger.snoozeUsed}'
      '&prayer=${trigger.prayer.name}'
      '&strictness=${trigger.strictness.name}'
      '${scheduledAtMs == null ? '' : '&scheduledAt=$scheduledAtMs'}'
      '${mergedQuery(trigger.merged)}';
}

/// `&merged=prayer:millis:strictness,…`, empty when nothing is merged.
String mergedQuery(List<DueOccurrence> merged) {
  if (merged.isEmpty) return '';
  final String members = merged
      .map(
        (DueOccurrence m) =>
            '${m.prayer.name}:${m.scheduledAt.millisecondsSinceEpoch}'
            ':${m.strictness.name}',
      )
      .join(',');
  return '&merged=$members';
}

/// Malformed entries are dropped: a bad location must still open the alarm.
List<DueOccurrence> mergedOfLocation(Uri uri) => <DueOccurrence>[
  for (final String entry in (uri.queryParameters['merged'] ?? '').split(','))
    ?_memberOf(entry.split(':')),
];

DueOccurrence? _memberOf(List<String> parts) {
  if (parts.length != 3) return null;
  final Prayer? prayer = Prayer.values.asNameMap()[parts[0]];
  final int? ms = int.tryParse(parts[1]);
  final AlarmStrictness? strictness = AlarmStrictness.values
      .asNameMap()[parts[2]];
  if (prayer == null || strictness == null || ms == null) return null;
  // Past this DateTime throws.
  if (ms <= 0 || ms > 8640000000000000) return null;
  return DueOccurrence(
    prayer: prayer,
    scheduledAt: DateTime.fromMillisecondsSinceEpoch(ms),
    strictness: strictness,
  );
}

Prayer prayerOfLocation(Uri uri) =>
    Prayer.values.asNameMap()[uri.queryParameters['prayer']] ?? Prayer.fajr;

AlarmStrictness strictnessOfLocation(Uri uri) =>
    AlarmStrictness.values.asNameMap()[uri.queryParameters['strictness']] ??
    AlarmStrictness.strict;

DateTime? scheduledAtOfLocation(Uri uri) {
  final int? ms = int.tryParse(uri.queryParameters['scheduledAt'] ?? '');
  return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
}

/// The part of a location that names the alarm, for the next screen of it.
String occurrenceQuery(Uri uri) {
  final String? scheduledAt = uri.queryParameters['scheduledAt'];
  return 'prayer=${prayerOfLocation(uri).name}'
      '&strictness=${strictnessOfLocation(uri).name}'
      '${scheduledAt == null ? '' : '&scheduledAt=$scheduledAt'}'
      '${mergedQuery(mergedOfLocation(uri))}';
}

/// The alarm a ringing or challenge location belongs to.
AlarmTrigger alarmOfLocation(Uri uri) => AlarmTrigger(
  isDryRun: uri.queryParameters['dryRun'] == 'true',
  snoozeUsed: uri.queryParameters['snoozeUsed'] == 'true',
  prayer: prayerOfLocation(uri),
  scheduledAt: scheduledAtOfLocation(uri),
  strictness: strictnessOfLocation(uri),
  merged: mergedOfLocation(uri),
);
