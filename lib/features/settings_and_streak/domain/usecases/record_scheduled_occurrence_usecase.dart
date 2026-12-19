import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/alarm_occurrence.dart';
import '../repositories/alarm_occurrence_repository.dart';
import '../repositories/settings_and_streak_repository.dart';
import 'cancel_future_occurrences_usecase.dart';

/// Records a freshly scheduled real alarm in the ledger, replacing the previous
/// future entry because the platform keeps a single pending alarm per prayer.
class RecordScheduledOccurrenceUseCase {
  const RecordScheduledOccurrenceUseCase(
    this._ledger,
    this._settings,
    this._cancelFuture,
  );

  final AlarmOccurrenceRepository _ledger;
  final SettingsAndStreakRepository _settings;
  final CancelFutureOccurrencesUseCase _cancelFuture;

  Future<Either<Failure, Unit>> call({
    required String prayerId,
    required DateTime scheduledAt,
    required bool isDryRun,
    required DateTime now,
  }) async {
    if (isDryRun) {
      return const Right(unit);
    }
    final cancelled = await _cancelFuture(prayerId: prayerId, now: now);
    if (cancelled.isLeft()) {
      return cancelled;
    }

    final settingsResult = await _settings.getSettings();
    return settingsResult.fold(Left.new, (settings) async {
      final vacation = settings.vacationMode;
      if (vacation != null && scheduledAt.isBefore(vacation.endDate)) {
        return const Right(unit);
      }

      final occurrence = AlarmOccurrence(
        prayerId: prayerId,
        scheduledAt: scheduledAt,
      );
      final existing = await _ledger.getAll();
      return existing.fold(Left.new, (entries) {
        final alreadyResolved = entries.any(
          (e) => e.key == occurrence.key && !e.isPending,
        );
        return alreadyResolved ? const Right(unit) : _ledger.save(occurrence);
      });
    });
  }
}
