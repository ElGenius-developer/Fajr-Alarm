import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/alarm_occurrence.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/prayer_result.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/prayer_result_repository.dart';
import 'package:fpdart/fpdart.dart';

final class PrayerHistorySummary {
  const PrayerHistorySummary({
    required this.prayer,
    required this.completed,
    required this.total,
  });

  final Prayer prayer;
  final int completed;
  final int total;

  @override
  bool operator ==(Object other) =>
      other is PrayerHistorySummary &&
      other.prayer == prayer &&
      other.completed == completed &&
      other.total == total;

  @override
  int get hashCode => Object.hash(prayer, completed, total);

  @override
  String toString() => 'PrayerHistorySummary($prayer, $completed/$total)';
}

/// Completed out of answered-or-missed alarms per non-Fajr prayer over the last
/// [prayerHistoryDays] days, in [Prayer] order.
///
/// Each alarm counts by how it ended, not by the prayer's level today: a prayer
/// that became light keeps its earlier strict or medium results, and its light
/// "stopped" results never enter the ratio. A prayer with nothing to count is
/// left out.
class GetOtherPrayerSummariesUseCase {
  const GetOtherPrayerSummariesUseCase({
    required this._results,
    required this._now,
  });

  final PrayerResultRepository _results;
  final DateTime Function() _now;

  Stream<void> get changes => _results.changes;

  Future<Either<Failure, List<PrayerHistorySummary>>> call() async {
    final now = _now();
    final today = localCalendarDay(now);
    final all = await _results.getAll();
    return all.map((entries) {
      final counted = entries.where(
        (r) =>
            !r.isPending &&
            r.outcome != AlarmOutcome.stopped &&
            !r.isOlderThanHistory(now) &&
            !localCalendarDay(r.scheduledAt).isAfter(today),
      );
      return List<PrayerHistorySummary>.unmodifiable([
        for (final prayer in Prayer.values)
          if (counted.any((r) => r.prayer == prayer))
            PrayerHistorySummary(
              prayer: prayer,
              completed: counted
                  .where(
                    (r) =>
                        r.prayer == prayer &&
                        r.outcome == AlarmOutcome.completed,
                  )
                  .length,
              total: counted.where((r) => r.prayer == prayer).length,
            ),
      ]);
    });
  }
}
