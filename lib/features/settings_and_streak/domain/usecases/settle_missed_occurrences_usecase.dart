import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/alarm_occurrence.dart';
import '../repositories/alarm_occurrence_repository.dart';
import '../repositories/settings_and_streak_repository.dart';

/// Settles pending occurrences whose local calendar day has ended: the streak
/// resets and each one counts as a not-completed alarm. Returns how many.
class SettleMissedOccurrencesUseCase {
  const SettleMissedOccurrencesUseCase(this._ledger, this._settings);

  final AlarmOccurrenceRepository _ledger;
  final SettingsAndStreakRepository _settings;

  /// When [isAlarmActive] is true the alarm that is ringing or snoozed right
  /// now (the latest pending occurrence already due) is left alone.
  Future<Either<Failure, int>> call({
    required DateTime now,
    bool isAlarmActive = false,
  }) async {
    final all = await _ledger.getAll();
    return all.fold(Left.new, (entries) async {
      final due =
          entries
              .where((e) => e.isPending && !e.scheduledAt.isAfter(now))
              .toList()
            ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      final activeKey = isAlarmActive && due.isNotEmpty ? due.last.key : null;
      final today = localCalendarDay(now);

      final toSettle = due
          .where(
            (e) =>
                localCalendarDay(e.scheduledAt).isBefore(today) &&
                e.key != activeKey,
          )
          .toList();
      if (toSettle.isEmpty) {
        return const Right(0);
      }

      for (final entry in toSettle) {
        final saved = await _ledger.save(
          entry.copyWith(status: OccurrenceStatus.missed),
        );
        if (saved.isLeft()) {
          return saved.map((_) => 0);
        }
      }

      final statsResult = await _settings.getStreakStats();
      return statsResult.fold(Left.new, (stats) async {
        final saved = await _settings.saveStreakStats(
          stats.copyWith(
            currentStreak: 0,
            totalAlarms: stats.totalAlarms + toSettle.length,
          ),
        );
        return saved.map((_) => toSettle.length);
      });
    });
  }
}
