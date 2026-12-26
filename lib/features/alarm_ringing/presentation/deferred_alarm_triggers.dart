import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';

/// Alarms that fired while the ringing or challenge screen was already open,
/// held until that one ends so none of them is lost.
class DeferredAlarmTriggers {
  final List<AlarmTrigger> _waiting = <AlarmTrigger>[];

  void add(AlarmTrigger trigger) {
    final int index = _waiting.indexWhere(
      (AlarmTrigger t) => isSameAlarm(t, trigger),
    );
    if (index < 0) {
      _waiting.add(trigger);
    } else if (trigger.merged.length > _waiting[index].merged.length) {
      _waiting[index] = trigger;
    }
  }

  void removeFinished(Prayer prayer, DateTime scheduledAt) {
    _waiting.removeWhere(
      (AlarmTrigger t) =>
          t.prayer == prayer && t.scheduledAt == scheduledAt && !t.isDryRun,
    );
  }

  AlarmTrigger? takeNext() => _waiting.isEmpty ? null : _waiting.removeAt(0);
}
