import 'package:fajr_alarm/features/alarm_ringing/domain/entities/finished_alarm.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/ring_session_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';

/// Hands the occurrences native code finished to the history. Returns them so
/// a caller about to record its own outcome can tell one is already taken.
class SettleFinishedAlarmsUseCase {
  SettleFinishedAlarmsUseCase(
    this._sessions,
    this._recorder, {
    this._onFinished,
  });

  final RingSessionRepository _sessions;
  final AlarmOutcomeRecorder _recorder;
  final void Function(FinishedAlarm)? _onFinished;
  final Set<(Prayer, DateTime)> _finished = <(Prayer, DateTime)>{};

  /// Whether that occurrence already has its outcome. Only remembered while
  /// the app lives, which is as long as its screens can.
  bool wasFinished(Prayer prayer, DateTime scheduledAt) =>
      _finished.contains((prayer, scheduledAt));

  Future<List<FinishedAlarm>> call() async {
    final result = await _sessions.takeFinished();
    final List<FinishedAlarm> finished = result.getOrElse((_) => const []);
    for (final FinishedAlarm alarm in finished) {
      _finished.add((alarm.prayer, alarm.scheduledAt));
      _onFinished?.call(alarm);
      await _recorder.record(
        prayer: alarm.prayer,
        scheduledAt: alarm.scheduledAt,
        outcome: alarm.outcome,
        at: alarm.at,
      );
    }
    return finished;
  }
}
