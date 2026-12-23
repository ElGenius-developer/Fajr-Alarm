import 'package:fajr_alarm/features/prayer_schedule/domain/entities/active_alarm.dart';

/// Tells the home screen which alarm is ringing or snoozed right now.
abstract interface class ActiveAlarmSource {
  /// Emits the current state on listen, then every change; null when no alarm
  /// is active.
  Stream<ActiveAlarm?> watch();
}
