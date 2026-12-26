import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';

/// One alarm occurrence whose time came, as a lead or a member of a merged ring.
class DueOccurrence {
  const DueOccurrence({
    required this.prayer,
    required this.scheduledAt,
    required this.strictness,
  });

  final Prayer prayer;
  final DateTime scheduledAt;
  final AlarmStrictness strictness;

  bool isSameOccurrence(DueOccurrence other) =>
      other.prayer == prayer && other.scheduledAt == scheduledAt;

  @override
  bool operator ==(Object other) =>
      other is DueOccurrence &&
      isSameOccurrence(other) &&
      other.strictness == strictness;

  @override
  int get hashCode => Object.hash(prayer, scheduledAt, strictness);
}
