import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';

/// Takes the alarms that fire while a Light Check is on screen, so none of
/// them replaces it.
class LightCheckAlarmInbox {
  AlarmTrigger? _checking;
  void Function(AlarmTrigger trigger)? _onTrigger;

  bool get isOpen => _onTrigger != null;

  bool get isCheckingRealAlarm => isOpen && !(_checking?.isDryRun ?? true);

  void open(AlarmTrigger checking, void Function(AlarmTrigger) onTrigger) {
    _checking = checking;
    _onTrigger = onTrigger;
  }

  void close() {
    _checking = null;
    _onTrigger = null;
  }

  /// False when no Light Check is open to keep [trigger].
  bool offer(AlarmTrigger trigger) {
    final void Function(AlarmTrigger)? onTrigger = _onTrigger;
    onTrigger?.call(trigger);
    return onTrigger != null;
  }
}
