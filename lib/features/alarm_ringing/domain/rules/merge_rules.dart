import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';

int _rank(AlarmStrictness strictness) => switch (strictness) {
  AlarmStrictness.light => 0,
  AlarmStrictness.medium => 1,
  AlarmStrictness.strict => 2,
};

/// The occurrence whose strictness, challenge and screen a merged ring uses:
/// Fajr, else the strictest, else the latest. Native code applies the same rule.
DueOccurrence leadOf(Iterable<DueOccurrence> due) =>
    due.reduce((lead, other) => _leads(other, lead) ? other : lead);

bool _leads(DueOccurrence a, DueOccurrence b) {
  if (a.prayer == Prayer.fajr) return true;
  if (b.prayer == Prayer.fajr) return false;
  final int difference = _rank(a.strictness) - _rank(b.strictness);
  return difference == 0
      ? a.scheduledAt.isAfter(b.scheduledAt)
      : difference > 0;
}

/// Whether [arriving] has to ring after the [open] challenge instead of merging
/// into it (FR-9.2).
bool outranks(DueOccurrence arriving, DueOccurrence open) =>
    open.prayer != Prayer.fajr &&
    (arriving.prayer == Prayer.fajr ||
        _rank(arriving.strictness) > _rank(open.strictness));

/// The prayers of a merged ring, in the order their times came.
List<Prayer> prayersInGroup(
  Prayer lead,
  DateTime? leadAt,
  List<DueOccurrence> merged,
) {
  if (merged.isEmpty || leadAt == null) return <Prayer>[lead];
  final List<(Prayer, DateTime)> all = <(Prayer, DateTime)>[
    (lead, leadAt),
    for (final DueOccurrence m in merged) (m.prayer, m.scheduledAt),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return <Prayer>[for (final (Prayer prayer, _) in all) prayer];
}
