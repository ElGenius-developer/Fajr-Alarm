import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';

enum ActiveAlarmPhase { ringing, snoozed }

/// The alarm that is ringing or snoozed, as the home screen shows it.
class ActiveAlarm {
  const ActiveAlarm({
    required this.prayers,
    required this.phase,
    required this.strictness,
    this.countdownEndsAt,
    this.onStartChallenge,
    this.onStop,
    this.isLightCheckEnough = false,
  });

  /// More than one when alarms merged into a single ring.
  final List<Prayer> prayers;
  final ActiveAlarmPhase phase;
  final AlarmStrictness strictness;

  /// When the next ring starts. Null when nothing is counting down.
  final DateTime? countdownEndsAt;

  /// Null when the alarm has no challenge to start.
  final void Function()? onStartChallenge;

  /// Null unless the alarm can simply be stopped (light).
  final void Function()? onStop;

  /// Whether a light check ends it while it is snoozed (#49).
  final bool isLightCheckEnough;
}
