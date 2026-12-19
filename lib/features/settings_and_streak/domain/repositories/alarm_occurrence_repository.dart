import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/alarm_occurrence.dart';

/// Ledger of the real alarms that were scheduled, independent of today's config.
abstract interface class AlarmOccurrenceRepository {
  Future<Either<Failure, List<AlarmOccurrence>>> getAll();

  /// Inserts or replaces the entry stored under [AlarmOccurrence.key].
  Future<Either<Failure, Unit>> save(AlarmOccurrence occurrence);

  Future<Either<Failure, Unit>> remove(String key);
}
