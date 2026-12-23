import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/prayer_result.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/prayer_result_repository.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/settings_and_streak_repository.dart';
import 'package:fpdart/fpdart.dart';

/// Mirrors the non-Fajr alarms now scheduled: future entries that are no longer
/// planned are dropped, entries already due are never touched.
class RecordScheduledPrayerResultsUseCase {
  const RecordScheduledPrayerResultsUseCase(this._results, this._settings);

  final PrayerResultRepository _results;
  final SettingsAndStreakRepository _settings;

  Future<Either<Failure, Unit>> call({
    required List<PlannedAlarmOccurrence> alarms,
    required DateTime now,
  }) async {
    final settingsResult = await _settings.getSettings();
    return settingsResult.fold(Left.new, (settings) async {
      final vacation = settings.vacationMode;
      final wanted = <String, PrayerResult>{};
      for (final alarm in alarms) {
        final at = alarm.scheduledAt;
        final paused = vacation != null && at.isBefore(vacation.endDate);
        if (alarm.prayer == Prayer.fajr || paused || !at.isAfter(now)) {
          continue;
        }
        final planned = PrayerResult(
          prayer: alarm.prayer,
          scheduledAt: at,
          strictness: alarm.strictness,
        );
        wanted[planned.key] = planned;
      }

      final removed = await _results.removeWhere(
        (r) =>
            r.isOlderThanHistory(now) ||
            (r.isPending &&
                r.scheduledAt.isAfter(now) &&
                !wanted.containsKey(r.key)),
      );
      if (removed.isLeft()) {
        return removed;
      }
      for (final planned in wanted.values) {
        final saved = await _results.update(
          planned.key,
          (current) => current == null || current.isPending ? planned : current,
        );
        if (saved.isLeft()) {
          return saved;
        }
      }
      return const Right(unit);
    });
  }
}
