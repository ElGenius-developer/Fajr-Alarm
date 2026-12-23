import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';

/// An occurrence native code finished on its own: missed, or stopped from the
/// system UI.
class FinishedAlarm {
  const FinishedAlarm({
    required this.prayer,
    required this.scheduledAt,
    required this.outcome,
    required this.at,
  });

  final Prayer prayer;
  final DateTime scheduledAt;
  final AlarmOutcome outcome;
  final DateTime at;
}
