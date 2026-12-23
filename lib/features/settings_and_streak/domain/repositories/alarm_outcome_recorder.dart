import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fpdart/fpdart.dart';

enum AlarmOutcome { completed, missed, stopped, overridden }

abstract interface class AlarmOutcomeRecorder {
  Future<Either<Failure, Unit>> record({
    required Prayer prayer,
    required DateTime scheduledAt,
    required AlarmOutcome outcome,
    required DateTime at,
    CompletionMethod? method,
  });
}
