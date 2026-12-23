import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/prayer_result.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/prayer_result_repository.dart';
import 'package:fpdart/fpdart.dart';

/// Records how a non-Fajr alarm ended. Fajr is ignored here: its ledger and
/// streak are written by [RecordAlarmCompletionUseCase]. Dry runs must not be
/// reported.
class RecordAlarmOutcomeUseCase implements AlarmOutcomeRecorder {
  const RecordAlarmOutcomeUseCase({required this._results, required this._now});

  final PrayerResultRepository _results;
  final DateTime Function() _now;

  @override
  Future<Either<Failure, Unit>> record({
    required Prayer prayer,
    required DateTime scheduledAt,
    required AlarmOutcome outcome,
    required DateTime at,
    CompletionMethod? method,
  }) async {
    if (prayer == Prayer.fajr) {
      return const Right(unit);
    }
    final incoming = PrayerResult(prayer: prayer, scheduledAt: scheduledAt);
    final saved = await _results.update(
      incoming.key,
      (current) =>
          (current ?? incoming).withOutcome(outcome, at, method: method),
    );
    if (saved.isLeft()) {
      return saved;
    }
    final now = _now();
    return _results.removeWhere((r) => r.isOlderThanHistory(now));
  }
}
