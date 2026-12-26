import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/merged_alarm_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/rules/merge_rules.dart';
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
    ActiveAlarmState state = ActiveAlarmState.ringing,
    List<DueOccurrence> merged = const <DueOccurrence>[],
  }) => due.add(
    ActiveOccurrence(
      prayer: occurrence.prayer,
      scheduledAt: occurrence.scheduledAt,
      strictness: occurrence.strictness,
      state: state,
      snoozeUsed: snoozeUsed,
      merged: merged,
    ),
  );

  /// What native code does by itself when [newcomer] fires and it cannot see
  /// an open screen: the lead rule alone decides who becomes a member.
  void mergeByItself(DueOccurrence newcomer) {
    add(newcomer);
    final DueOccurrence lead = leadOf(due.map((a) => a.occurrence));
    for (final ActiveOccurrence other in List<ActiveOccurrence>.of(due)) {
      if (!other.occurrence.isSameOccurrence(lead)) {
        _join(other.occurrence, lead);
      }
    }
  }

  /// Ends [prayer] as native code does: a lead drops its members with it.
  void end(Prayer prayer) {
    due.removeWhere((a) => a.prayer == prayer);
    for (final ActiveOccurrence lead in List<ActiveOccurrence>.of(due)) {
      if (lead.merged.any((m) => m.prayer == prayer)) {
        _replace(lead, <DueOccurrence>[
          for (final DueOccurrence m in lead.merged)
            if (m.prayer != prayer) m,
        ]);
      }
    }
  }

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
    final ActiveOccurrence? holder = _find(member);
    if (holder != null && holder.merged.any(lead.isSameOccurrence)) {
      // The member asked to lead: the two swap roles.
      due.remove(holder);
      add(
        lead,
        snoozeUsed: holder.snoozeUsed,
        state: holder.state,
        merged: <DueOccurrence>[
          holder.occurrence,
          for (final DueOccurrence m in holder.merged)
            if (!m.isSameOccurrence(lead)) m,
        ],
      );
      return const Right(unit);
    }
    _join(member, lead);
    return const Right(unit);
  }

  void _join(DueOccurrence member, DueOccurrence lead) {
    final ActiveOccurrence? target = _find(lead);
    if (target == null) return;
    final ActiveOccurrence? former = _find(member);
    if (former != null) due.remove(former);
    _replace(target, <DueOccurrence>[
      ...target.merged,
      member,
      ...?former?.merged,
    ]);
  }

  ActiveOccurrence? _find(DueOccurrence occurrence) =>
      due.where((a) => a.occurrence.isSameOccurrence(occurrence)).firstOrNull;

  void _replace(ActiveOccurrence lead, List<DueOccurrence> merged) {
    final int index = due.indexOf(lead);
    due.removeAt(index);
    add(
      lead.occurrence,
      snoozeUsed: lead.snoozeUsed,
      state: lead.state,
      merged: merged,
    );
    due.insert(index, due.removeLast());
  }
}

DueOccurrence dueAt(
  Prayer prayer,
  DateTime at, [
  AlarmStrictness strictness = AlarmStrictness.strict,
]) => DueOccurrence(prayer: prayer, scheduledAt: at, strictness: strictness);
