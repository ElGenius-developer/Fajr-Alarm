import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/strictness_rules.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/active_alarm_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/rules/merge_rules.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/active_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/active_alarm_source.dart';

/// Feeds the home card from the natively held active occurrence.
class RingSessionActiveAlarmSource implements ActiveAlarmSource {
  const RingSessionActiveAlarmSource({
    required this._activeAlarms,
    required this._onStartChallenge,
    required this._onStop,
  });

  final ActiveAlarmRepository _activeAlarms;
  final void Function(ActiveOccurrence) _onStartChallenge;
  final Future<void> Function(ActiveOccurrence) _onStop;

  @override
  Stream<ActiveAlarm?> watch() => _activeAlarms.watch().map(_toCard);

  ActiveAlarm? _toCard(ActiveOccurrence? active) {
    if (active == null) return null;
    final bool isSnoozed = active.state == ActiveAlarmState.snoozed;
    final bool hasChallenge = active.strictness.hasChallenge;
    return ActiveAlarm(
      prayers: prayersInGroup(active.prayer, active.scheduledAt, active.merged),
      phase: isSnoozed ? ActiveAlarmPhase.snoozed : ActiveAlarmPhase.ringing,
      strictness: active.strictness,
      countdownEndsAt: isSnoozed ? active.nextRingAt : null,
      onStartChallenge: hasChallenge ? () => _onStartChallenge(active) : null,
      // Only a light alarm can be ended without its challenge.
      onStop: hasChallenge ? null : () => _onStop(active),
      isLightCheckEnough: isSnoozed && hasChallenge,
    );
  }
}
