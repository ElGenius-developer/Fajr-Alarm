import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';

/// Alarms that fired while the ringing or challenge screen was already open,
/// held until that one ends so none of them is lost.
class DeferredAlarmTriggers {
  final List<AlarmTrigger> _waiting = <AlarmTrigger>[];

  void add(AlarmTrigger trigger) {
    if (!_waiting.any((AlarmTrigger t) => isSameAlarm(t, trigger))) {
      _waiting.add(trigger);
    }
  }

  AlarmTrigger? takeNext() => _waiting.isEmpty ? null : _waiting.removeAt(0);
}

/// Whether both triggers are rings of one occurrence. An unknown time matches
/// any time of the same prayer.
bool isSameAlarm(AlarmTrigger a, AlarmTrigger b) =>
    a.prayer == b.prayer &&
    a.isDryRun == b.isDryRun &&
    (a.scheduledAt == null ||
        b.scheduledAt == null ||
        a.scheduledAt == b.scheduledAt);
