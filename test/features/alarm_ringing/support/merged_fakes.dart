import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/merged_alarm_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fpdart/fpdart.dart';

/// The native group bookkeeping of the channel contract, in memory.
class FakeMergedAlarms implements MergedAlarmRepository {
  final List<ActiveOccurrence> due = <ActiveOccurrence>[];
  final List<(Prayer, Prayer)> absorbed = <(Prayer, Prayer)>[];
  bool failsToRead = false;
  bool failsToAbsorb = false;

  void add(
    DueOccurrence occurrence, {
    bool snoozeUsed = false,
    List<DueOccurrence> merged = const <DueOccurrence>[],
  }) => due.add(
    ActiveOccurrence(
      prayer: occurrence.prayer,
      scheduledAt: occurrence.scheduledAt,
      strictness: occurrence.strictness,
      state: ActiveAlarmState.ringing,
      snoozeUsed: snoozeUsed,
      merged: merged,
    ),
  );

  void end(Prayer prayer) => due.removeWhere((a) => a.prayer == prayer);

  @override
  Future<Either<Failure, List<ActiveOccurrence>>> readDue() async => failsToRead
      ? const Left(Failure.platform(message: 'read failed'))
      : Right(List<ActiveOccurrence>.of(due));

  @override
  Future<Either<Failure, Unit>> absorb({
    required DueOccurrence member,
    required DueOccurrence lead,
  }) async {
    if (failsToAbsorb) {
      return const Left(Failure.platform(message: 'absorb failed'));
    }
    absorbed.add((member.prayer, lead.prayer));
    final int leadIndex = due.indexWhere(
      (a) => a.occurrence.isSameOccurrence(lead),
    );
    if (leadIndex < 0) return const Right(unit);
    final ActiveOccurrence? former = due
        .where((a) => a.occurrence.isSameOccurrence(member))
        .firstOrNull;
    final ActiveOccurrence target = due[leadIndex];
    add(
      target.occurrence,
      snoozeUsed: target.snoozeUsed,
      merged: <DueOccurrence>[...target.merged, member, ...?former?.merged],
    );
    due[leadIndex] = due.removeLast();
    due.removeWhere((a) => a.occurrence.isSameOccurrence(member));
    return const Right(unit);
  }
}

DueOccurrence dueAt(
  Prayer prayer,
  DateTime at, [
  AlarmStrictness strictness = AlarmStrictness.strict,
]) => DueOccurrence(prayer: prayer, scheduledAt: at, strictness: strictness);
