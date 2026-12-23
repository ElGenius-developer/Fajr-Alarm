import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/finished_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fpdart/fpdart.dart';

/// Commands on the native ring session of a medium or light occurrence.
abstract interface class RingSessionRepository {
  /// Silences the ring and rings again in 5 minutes.
  Future<Either<Failure, Unit>> snooze({
    required Prayer prayer,
    required DateTime scheduledAt,
  });

  /// The Stop button: ends a light alarm, uses one ring of a medium one.
  Future<Either<Failure, Unit>> stopRing({
    required Prayer prayer,
    required DateTime scheduledAt,
  });

  /// Keeps a medium alarm silent while the challenge screen is open. Call it
  /// again while the screen stays open; without that it rings 5 minutes later.
  Future<Either<Failure, Unit>> holdForChallenge({
    required Prayer prayer,
    required DateTime scheduledAt,
  });

  /// The challenge screen was left unfinished.
  Future<Either<Failure, Unit>> leaveChallenge({
    required Prayer prayer,
    required DateTime scheduledAt,
  });

  /// Returns and clears the occurrences native code finished.
  Future<Either<Failure, List<FinishedAlarm>>> takeFinished();
}
