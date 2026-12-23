import 'dart:developer' as developer;

import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../prayer_schedule/domain/entities/prayer.dart';
import '../entities/alarm_occurrence.dart';
import '../repositories/alarm_outcome_recorder.dart';
import '../repositories/alarm_occurrence_repository.dart';
import '../repositories/settings_and_streak_repository.dart';
import 'settle_missed_prayer_results_usecase.dart';

/// Settles pending occurrences whose local calendar day has ended: the streak
/// resets and each one counts as a not-completed alarm. Returns how many.
class SettleMissedOccurrencesUseCase {
  const SettleMissedOccurrencesUseCase(
    this._ledger,
    this._settings, [
    this._settleOtherPrayers,
    this._recorder,
  ]);

  final AlarmOccurrenceRepository _ledger;
  final SettingsAndStreakRepository _settings;
  final SettleMissedPrayerResultsUseCase? _settleOtherPrayers;
  final AlarmOutcomeRecorder? _recorder;

  /// When [isAlarmActive] is true the alarm that is ringing or snoozed right
  /// now (the latest pending occurrence already due) is left alone.
  Future<Either<Failure, int>> call({
    required DateTime now,
    bool isAlarmActive = false,
  }) async {
    final others = await _settleOtherPrayers?.call(
      now: now,
      isAlarmActive: isAlarmActive,
    );
    // A history failure must not stop the Fajr streak from being settled.
    others?.mapLeft(
      (failure) => developer.log(
        'Prayer history not settled: ${failure.message}',
        name: 'prayer_history',
      ),
    );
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
        final Prayer? prayer = Prayer.values.asNameMap()[entry.prayerId];
        if (prayer != null) {
          await _recorder?.record(
            prayer: prayer,
            scheduledAt: entry.scheduledAt,
            outcome: AlarmOutcome.missed,
            at: now,
          );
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
