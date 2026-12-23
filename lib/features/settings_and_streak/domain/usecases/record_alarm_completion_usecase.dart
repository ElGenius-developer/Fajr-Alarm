import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/alarm_occurrence.dart';
import '../entities/completion_method.dart';
import '../entities/streak_stats.dart';
import '../repositories/alarm_occurrence_repository.dart';
import '../repositories/settings_and_streak_repository.dart';

/// Updates Streak & Local-Only KPIs after an alarm finishes, skipping dry-runs.
/// Only Fajr counts: any other [prayerId] leaves the stats untouched.
///
/// With [completedAt] the result is attributed to the ledger occurrence that
/// came due last, so each occurrence is recorded once and never also as missed.
class RecordAlarmCompletionUseCase {
  const RecordAlarmCompletionUseCase(this._repository, this._ledger);

  final SettingsAndStreakRepository _repository;
  final AlarmOccurrenceRepository _ledger;

  Future<Either<Failure, StreakStats>> call({
    required int timeToWakeSeconds,
    required bool isDryRun,
    required bool completed,
    DateTime? completedAt,
    String prayerId = fajrPrayerId,
    CompletionMethod? method,
  }) async {
    final statsResult = await _repository.getStreakStats();
    return statsResult.fold(Left.new, (stats) async {
      if (isDryRun || prayerId != fajrPrayerId) {
        return Right(stats);
      }

      if (completedAt != null) {
        final resolution = await _resolveOccurrence(
          prayerId,
          completedAt,
          completed,
          method,
        );
        final failure = resolution.fold((f) => f, (_) => null);
        if (failure != null) {
          return Left(failure);
        }
        final skip = switch (resolution.getOrElse((_) => _Resolution.none)) {
          _Resolution.alreadyRecorded => true,
          _Resolution.resolvedNow => false,
          _Resolution.none => _isRepeatOrFrozenCompletion(
            stats,
            completed,
            completedAt,
          ),
        };
        if (skip) {
          return Right(stats);
        }
      }

      final sanitizedSeconds = timeToWakeSeconds < 0 ? 0 : timeToWakeSeconds;
      final nextTotal = stats.totalAlarms + 1;

      if (!completed) {
        final nextStreak = stats.isFrozen ? stats.currentStreak : 0;
        return _repository.saveStreakStats(
          stats.copyWith(totalAlarms: nextTotal, currentStreak: nextStreak),
        );
      }

      final nextStreak = stats.currentStreak + 1;
      final nextLongest = nextStreak > stats.longestStreak
          ? nextStreak
          : stats.longestStreak;

      return _repository.saveStreakStats(
        stats.copyWith(
          currentStreak: nextStreak,
          longestStreak: nextLongest,
          totalAlarms: nextTotal,
          completedAlarms: stats.completedAlarms + 1,
          totalTimeToWakeSeconds:
              stats.totalTimeToWakeSeconds + sanitizedSeconds,
          lastCompletedDate: completedAt ?? stats.lastCompletedDate,
        ),
      );
    });
  }

  /// Alarms scheduled before the ledger existed have no entry; they fall back
  /// to a same-day check, and never grow the streak while it is frozen.
  bool _isRepeatOrFrozenCompletion(
    StreakStats stats,
    bool completed,
    DateTime completedAt,
  ) {
    if (!completed) {
      return false;
    }
    if (stats.isFrozen) {
      return true;
    }
    final last = stats.lastCompletedDate;
    return last != null &&
        localCalendarDay(last) == localCalendarDay(completedAt);
  }

  Future<Either<Failure, _Resolution>> _resolveOccurrence(
    String prayerId,
    DateTime completedAt,
    bool completed,
    CompletionMethod? method,
  ) async {
    final all = await _ledger.getAll();
    return all.fold(Left.new, (entries) async {
      final due =
          entries
              .where(
                (e) =>
                    e.prayerId == prayerId &&
                    !e.scheduledAt.isAfter(completedAt),
              )
              .toList()
            ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      if (due.isEmpty) {
        return const Right(_Resolution.none);
      }
      final occurrence = due.last;
      if (!occurrence.isPending) {
        return const Right(_Resolution.alreadyRecorded);
      }
      final saved = await _ledger.save(
        occurrence.copyWith(
          status: completed
              ? OccurrenceStatus.completed
              : OccurrenceStatus.overridden,
          method: completed ? method : null,
        ),
      );
      return saved.map((_) => _Resolution.resolvedNow);
    });
  }
}

enum _Resolution { none, alreadyRecorded, resolvedNow }
