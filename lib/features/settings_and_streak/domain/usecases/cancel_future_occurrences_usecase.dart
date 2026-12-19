import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../repositories/alarm_occurrence_repository.dart';

/// Drops pending occurrences that have not come due yet (alarm turned off,
/// vacation started). Occurrences already due are kept so a miss is not erased.
class CancelFutureOccurrencesUseCase {
  const CancelFutureOccurrencesUseCase(this._ledger);

  final AlarmOccurrenceRepository _ledger;

  Future<Either<Failure, Unit>> call({
    required String prayerId,
    required DateTime now,
  }) async {
    final all = await _ledger.getAll();
    return all.fold(Left.new, (entries) async {
      for (final entry in entries) {
        if (entry.prayerId == prayerId &&
            entry.isPending &&
            entry.scheduledAt.isAfter(now)) {
          final removed = await _ledger.remove(entry.key);
          if (removed.isLeft()) {
            return removed;
          }
        }
      }
      return const Right(unit);
    });
  }
}
