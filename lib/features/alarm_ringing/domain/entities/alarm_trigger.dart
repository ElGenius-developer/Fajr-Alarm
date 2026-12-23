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
  });

  final bool isDryRun;
  final bool snoozeUsed;
  final Prayer prayer;
  final DateTime? scheduledAt;
  final AlarmStrictness strictness;
}
