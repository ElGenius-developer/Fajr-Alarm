import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/resolve_merged_alarm_usecase.dart';

/// Merges arriving alarms one at a time: two triggers can come together, and
/// an alarm must not join a group that is being ended.
class AlarmMerger {
  AlarmMerger(this.alarms, {this.patience = const Duration(seconds: 10)});

  final ResolveMergedAlarmUseCase alarms;

  /// How long a stuck platform call may hold the alarms behind it.
  final Duration patience;

  /// The real alarm that ended last, with its members.
  AlarmTrigger? lastEnded;

  Future<void>? _last;

  /// Runs [task] after every task added before it.
  Future<T> inOrder<T>(Future<T> Function() task) {
    final Future<void>? previous = _last;
    final Future<T> result = previous == null
        ? task()
        : previous.then((_) => task());
    _last = result
        .then<void>((_) {}, onError: (_) {})
        .timeout(patience, onTimeout: () {});
    return result;
  }

  /// Whether [trigger] rang just before its alarm ended and was handled after.
  /// Anything uncertain counts as not ended, so it rings.
  Future<bool> hasEnded(AlarmTrigger trigger) async {
    final AlarmTrigger? ended = lastEnded;
    if (ended?.scheduledAt == null || trigger.scheduledAt == null) return false;
    return ended!.covers(trigger) &&
        !await alarms
            .mayBeDue(trigger)
            .timeout(patience, onTimeout: () => true);
  }

  /// Call when a screen opens for [open]. Not from inside [inOrder].
  Future<void> claimLead(DueOccurrence open) =>
      inOrder(() => alarms.claimLead(open).timeout(patience, onTimeout: () {}));

  Future<AlarmTrigger> merge(
    AlarmTrigger arriving, {
    DueOccurrence? openChallenge,
    AlarmTrigger? ended,
  }) => alarms(
    arriving,
    openChallenge: openChallenge,
    ended: ended,
  ).timeout(patience, onTimeout: () => arriving);
}

AlarmMerger? get alarmMerger =>
    sl.isRegistered<AlarmMerger>() ? sl<AlarmMerger>() : null;

Future<T> inAlarmOrder<T>(Future<T> Function() task) =>
    alarmMerger?.inOrder(task) ?? task();
