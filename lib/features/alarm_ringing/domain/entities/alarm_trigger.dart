import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';

/// A native alarm that started ringing: which prayer, which occurrence and how
/// strict. Payloads from before multi-alarm scheduling read as Fajr/strict.
class AlarmTrigger {
  const AlarmTrigger({
    required this.isDryRun,
    required this.snoozeUsed,
    this.prayer = Prayer.fajr,
    this.scheduledAt,
    this.strictness = AlarmStrictness.strict,
    this.merged = const <DueOccurrence>[],
  });

  final bool isDryRun;
  final bool snoozeUsed;
  final Prayer prayer;
  final DateTime? scheduledAt;
  final AlarmStrictness strictness;

  /// The other occurrences ringing with this one, which leads them.
  final List<DueOccurrence> merged;

  /// Null when the occurrence time is unknown.
  DueOccurrence? get occurrence {
    final DateTime? at = scheduledAt;
    return at == null
        ? null
        : DueOccurrence(
            prayer: prayer,
            scheduledAt: at,
            strictness: strictness,
          );
  }

  /// Whether [other] is this alarm or one merged into it.
  bool covers(AlarmTrigger other) =>
      isSameAlarm(this, other) ||
      !isDryRun &&
          !other.isDryRun &&
          merged.any(
            (DueOccurrence m) =>
                m.prayer == other.prayer &&
                (other.scheduledAt == null ||
                    other.scheduledAt == m.scheduledAt),
          );

  AlarmTrigger withMerged(List<DueOccurrence> members, {bool? snoozeUsed}) =>
      AlarmTrigger(
        isDryRun: isDryRun,
        snoozeUsed: snoozeUsed ?? this.snoozeUsed,
        prayer: prayer,
        scheduledAt: scheduledAt,
        strictness: strictness,
        merged: members,
      );
}

/// Whether both triggers are rings of one occurrence. An unknown time matches
/// any time of the same prayer.
bool isSameAlarm(AlarmTrigger a, AlarmTrigger b) =>
    a.prayer == b.prayer &&
    a.isDryRun == b.isDryRun &&
    (a.scheduledAt == null ||
        b.scheduledAt == null ||
        a.scheduledAt == b.scheduledAt);
