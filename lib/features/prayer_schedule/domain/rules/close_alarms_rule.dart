import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';

/// Alarms closer together than this merge into one ring (FR-9.4).
const Duration closeAlarmsGap = Duration(minutes: 15);

/// Prayers that have a planned alarm less than [closeAlarmsGap] from one of
/// [prayer]'s. [planned] holds the real alarm times, so a Dhuhr silenced by
/// Jumuah never counts.
List<Prayer> prayersCloseTo(
  Prayer prayer,
  List<PlannedAlarmOccurrence> planned,
) {
  final Iterable<DateTime> own = planned
      .where((PlannedAlarmOccurrence o) => o.prayer == prayer)
      .map((PlannedAlarmOccurrence o) => o.scheduledAt);
  return List<Prayer>.unmodifiable(<Prayer>{
    for (final PlannedAlarmOccurrence other in planned)
      if (other.prayer != prayer &&
          own.any(
            (DateTime t) =>
                t.difference(other.scheduledAt).abs() < closeAlarmsGap,
          ))
        other.prayer,
  });
}
