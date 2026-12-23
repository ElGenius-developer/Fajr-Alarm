import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/finished_alarm.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/active_alarm_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/prayer_active_alarm_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/ring_session_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fpdart/fpdart.dart';

class FakeRingSessions implements RingSessionRepository {
  final List<String> calls = <String>[];
  List<FinishedAlarm> finished = <FinishedAlarm>[];

  Future<Either<Failure, Unit>> _call(String name, Prayer prayer) async {
    calls.add('$name ${prayer.name}');
    return const Right(unit);
  }

  @override
  Future<Either<Failure, Unit>> snooze({
    required Prayer prayer,
    required DateTime scheduledAt,
  }) => _call('snooze', prayer);

  @override
  Future<Either<Failure, Unit>> stopRing({
    required Prayer prayer,
    required DateTime scheduledAt,
  }) => _call('stop', prayer);

  @override
  Future<Either<Failure, Unit>> holdForChallenge({
    required Prayer prayer,
    required DateTime scheduledAt,
  }) => _call('hold', prayer);

  @override
  Future<Either<Failure, Unit>> leaveChallenge({
    required Prayer prayer,
    required DateTime scheduledAt,
  }) => _call('leave', prayer);

  @override
  Future<Either<Failure, List<FinishedAlarm>>> takeFinished() async {
    final List<FinishedAlarm> taken = finished;
    finished = <FinishedAlarm>[];
    return Right(taken);
  }
}

class FakeActiveAlarms
    implements ActiveAlarmRepository, PrayerActiveAlarmRepository {
  ActiveOccurrence? active;

  /// Active occurrences [read] does not report, behind the first one.
  List<ActiveOccurrence> others = <ActiveOccurrence>[];

  @override
  Future<Either<Failure, ActiveOccurrence?>> readFor(Prayer prayer) async =>
      Right(
        <ActiveOccurrence?>[
          active,
          ...others,
        ].where((ActiveOccurrence? a) => a?.prayer == prayer).firstOrNull,
      );

  @override
  Future<Either<Failure, ActiveOccurrence?>> read() async => Right(active);

  @override
  Stream<ActiveOccurrence?> watch() => Stream<ActiveOccurrence?>.value(active);
}

class RecordingOutcomes implements AlarmOutcomeRecorder {
  final List<(Prayer, DateTime, AlarmOutcome)> records =
      <(Prayer, DateTime, AlarmOutcome)>[];
  final List<CompletionMethod?> methods = <CompletionMethod?>[];

  @override
  Future<Either<Failure, Unit>> record({
    required Prayer prayer,
    required DateTime scheduledAt,
    required AlarmOutcome outcome,
    required DateTime at,
    CompletionMethod? method,
  }) async {
    records.add((prayer, scheduledAt, outcome));
    methods.add(method);
    return const Right(unit);
  }
}
