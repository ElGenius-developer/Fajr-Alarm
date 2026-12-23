import 'package:fajr_alarm/features/prayer_schedule/domain/entities/active_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/active_alarm_source.dart';

/// Reports that nothing is active, until the ringing engine can say otherwise.
class NoActiveAlarmSource implements ActiveAlarmSource {
  const NoActiveAlarmSource();

  @override
  Stream<ActiveAlarm?> watch() => Stream<ActiveAlarm?>.value(null);
}
