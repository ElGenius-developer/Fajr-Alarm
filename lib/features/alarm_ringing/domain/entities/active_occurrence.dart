import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/strictness_rules.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';

enum ActiveAlarmState { ringing, snoozed, challenge }

/// The alarm that is ringing, snoozed or being answered right now.
class ActiveOccurrence {
  const ActiveOccurrence({
    required this.prayer,
    required this.scheduledAt,
    required this.strictness,
    required this.state,
    this.nextRingAt,
    this.ringsUsed = 1,
    this.isDryRun = false,
    this.snoozeUsed = false,
    this.merged = const <DueOccurrence>[],
  });

  final Prayer prayer;
  final DateTime scheduledAt;
  final AlarmStrictness strictness;
  final ActiveAlarmState state;

  /// When it rings again; null while ringing and after the last ring.
  final DateTime? nextRingAt;
  final int ringsUsed;
  final bool isDryRun;

  /// The strict one-time snooze is spent.
  final bool snoozeUsed;

  /// The other occurrences ringing with this one, which leads them.
  final List<DueOccurrence> merged;

  DueOccurrence get occurrence => DueOccurrence(
    prayer: prayer,
    scheduledAt: scheduledAt,
    strictness: strictness,
  );

  bool get canSnooze {
    final int? max = strictness.maxRings;
    return max == null || ringsUsed < max;
  }

  /// Whether the alarm of [other] may not be turned off or edited now.
  bool locks(Prayer other) =>
      !isDryRun && other == prayer && strictness.isLockedWhileActive;

  @override
  bool operator ==(Object other) =>
      other is ActiveOccurrence &&
      other.prayer == prayer &&
      other.scheduledAt == scheduledAt &&
      other.strictness == strictness &&
      other.state == state &&
      other.nextRingAt == nextRingAt &&
      other.ringsUsed == ringsUsed &&
      other.isDryRun == isDryRun &&
      other.snoozeUsed == snoozeUsed &&
      other.merged.length == merged.length &&
      other.merged.indexed.every(
        ((int, DueOccurrence) m) => merged[m.$1] == m.$2,
      );

  @override
  int get hashCode => Object.hash(
    prayer,
    scheduledAt,
    strictness,
    state,
    nextRingAt,
    ringsUsed,
    isDryRun,
    snoozeUsed,
    Object.hashAll(merged),
  );
}
