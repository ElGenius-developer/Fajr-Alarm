import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/alarm_occurrence.dart';
import '../repositories/alarm_occurrence_repository.dart';
import '../repositories/settings_and_streak_repository.dart';

/// Records the full set of real alarms now scheduled for one prayer, replacing
/// the not-yet-due pending entries that are no longer scheduled.
///
/// Entries already due stay: a miss must not be erased by rescheduling, and a
/// later time on the same day never replaces an occurrence that already rang.
class RecordScheduledOccurrencesUseCase {
  const RecordScheduledOccurrencesUseCase(this._ledger, this._settings);

  final AlarmOccurrenceRepository _ledger;
  final SettingsAndStreakRepository _settings;

  Future<Either<Failure, Unit>> call({
    required String prayerId,
    required List<DateTime> scheduledTimes,
    required DateTime now,
  }) async {
    final settingsResult = await _settings.getSettings();
    return settingsResult.fold(Left.new, (settings) async {
      final vacation = settings.vacationMode;
      final wanted = scheduledTimes
          .where((at) => vacation == null || !at.isBefore(vacation.endDate))
          .toList();

      final existing = await _ledger.getAll();
      return existing.fold(Left.new, (entries) async {
        final cancelled = await _dropStaleFutureEntries(
          entries: entries,
          prayerId: prayerId,
          now: now,
          wanted: wanted,
        );
        if (cancelled.isLeft()) {
          return cancelled;
        }
        for (final at in wanted) {
          final occurrence = AlarmOccurrence(
            prayerId: prayerId,
            scheduledAt: at,
          );
          final current = entries.where((e) => e.key == occurrence.key);
          final blocked = current.any(
            (e) => !e.isPending || !e.scheduledAt.isAfter(now),
          );
          final identical = current.any(
            (e) => e.isPending && e.scheduledAt == at,
          );
          if (blocked || identical) {
            continue;
          }
          final saved = await _ledger.save(occurrence);
          if (saved.isLeft()) {
            return saved;
          }
        }
        return const Right(unit);
      });
    });
  }

  Future<Either<Failure, Unit>> _dropStaleFutureEntries({
    required List<AlarmOccurrence> entries,
    required String prayerId,
    required DateTime now,
    required List<DateTime> wanted,
  }) async {
    for (final entry in entries) {
      final stale =
          entry.prayerId == prayerId &&
          entry.isPending &&
          entry.scheduledAt.isAfter(now) &&
          !wanted.contains(entry.scheduledAt);
      if (stale) {
        final removed = await _ledger.remove(entry.key);
        if (removed.isLeft()) {
          return removed;
        }
      }
    }
    return const Right(unit);
  }
}
