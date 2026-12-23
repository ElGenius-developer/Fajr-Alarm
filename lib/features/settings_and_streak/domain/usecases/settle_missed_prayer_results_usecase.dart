import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/alarm_occurrence.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/prayer_result_repository.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/settings_and_streak_repository.dart';
import 'package:fpdart/fpdart.dart';

/// Marks strict and medium non-Fajr alarms whose day ended without a result as
/// missed, and prunes old history. Light alarms are never missed.
class SettleMissedPrayerResultsUseCase {
  const SettleMissedPrayerResultsUseCase(this._results, this._settings);

  final PrayerResultRepository _results;
  final SettingsAndStreakRepository _settings;

  /// When [isAlarmActive] is true the latest alarm already due is left alone:
  /// it may be the one ringing right now.
  Future<Either<Failure, Unit>> call({
    required DateTime now,
    bool isAlarmActive = false,
  }) async {
    final settingsResult = await _settings.getSettings();
    return settingsResult.fold(Left.new, (settings) async {
      final pruned = await _results.removeWhere(
        (r) => r.isOlderThanHistory(now),
      );
      if (pruned.isLeft()) {
        return pruned;
      }
      final all = await _results.getAll();
      return all.fold(Left.new, (entries) async {
        final due =
            entries
                .where((r) => r.isPending && !r.scheduledAt.isAfter(now))
                .toList()
              ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
        final activeKey = isAlarmActive && due.isNotEmpty ? due.last.key : null;
        final today = localCalendarDay(now);
        final vacation = settings.vacationMode;

        for (final entry in due) {
          if (!localCalendarDay(entry.scheduledAt).isBefore(today) ||
              entry.key == activeKey ||
              entry.strictness == AlarmStrictness.light) {
            continue;
          }
          if (vacation != null && vacation.isActiveAt(entry.scheduledAt)) {
            continue;
          }
          final saved = await _results.update(
            entry.key,
            (current) =>
                (current ?? entry).withOutcome(AlarmOutcome.missed, now),
          );
          if (saved.isLeft()) {
            return saved;
          }
        }
        return const Right(unit);
      });
    });
  }
}
