import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fpdart/fpdart.dart';

/// The native bookkeeping of alarms that ring as one (FR-09).
abstract interface class MergedAlarmRepository {
  /// Every due occurrence that is not a member of another, oldest first.
  Future<Either<Failure, List<ActiveOccurrence>>> readDue();

  /// Makes [member] ring as part of [lead]: its own rings stop.
  Future<Either<Failure, Unit>> absorb({
    required DueOccurrence member,
    required DueOccurrence lead,
  });
}
