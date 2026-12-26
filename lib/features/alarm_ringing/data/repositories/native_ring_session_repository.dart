import 'dart:async';

import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/data/models/active_alarm_payload.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/finished_alarm.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/active_alarm_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/merged_alarm_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/prayer_active_alarm_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/ring_session_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter/services.dart';
import 'package:fpdart/fpdart.dart';

/// Ring sessions over the alarm platform channel. Native code changes them by
/// itself (a ring times out, the system Stop button), so watchers are polled.
class NativeRingSessionRepository
    implements
        RingSessionRepository,
        ActiveAlarmRepository,
        PrayerActiveAlarmRepository,
        MergedAlarmRepository {
  NativeRingSessionRepository({
    MethodChannel? channel,
    this.pollInterval = const Duration(seconds: 5),
  }) : _channel =
           channel ??
           const MethodChannel('com.elgenius.fajralarm/alarm_platform');

  final MethodChannel _channel;
  final Duration pollInterval;

  late final StreamController<ActiveOccurrence?> _changes =
      StreamController<ActiveOccurrence?>.broadcast(
        onListen: _startPolling,
        onCancel: _stopPolling,
      );
  Timer? _poll;
  ActiveOccurrence? _lastEmitted;

  @override
  Future<Either<Failure, ActiveOccurrence?>> read() => _read(null);

  @override
  Future<Either<Failure, ActiveOccurrence?>> readFor(Prayer prayer) =>
      _read(<String, Object?>{'prayer': prayer.name});

  Future<Either<Failure, ActiveOccurrence?>> _read(
    Map<String, Object?>? arguments,
  ) => _guard(() async {
    final Map<Object?, Object?>? map = await _channel
        .invokeMapMethod<Object?, Object?>('getActiveAlarm', arguments);
    return map == null ? null : parseActiveAlarm(map);
  });

  @override
  Future<Either<Failure, List<ActiveOccurrence>>> readDue() => _guard(() async {
    final List<Object?> raw =
        await _channel.invokeListMethod<Object?>('getActiveAlarms') ??
        const <Object?>[];
    return <ActiveOccurrence>[
      for (final Object? entry in raw)
        if (entry is Map<Object?, Object?>) ?parseActiveAlarm(entry),
    ];
  });

  @override
  Future<Either<Failure, Unit>> absorb({
    required DueOccurrence member,
    required DueOccurrence lead,
  }) async {
    final result = await _guard(() async {
      await _channel.invokeMethod<void>('absorbAlarm', <String, Object?>{
        'prayer': member.prayer.name,
        'scheduledAtEpochMillis': member.scheduledAt.millisecondsSinceEpoch,
        'strictness': member.strictness.name,
        'leadPrayer': lead.prayer.name,
        'leadScheduledAtEpochMillis': lead.scheduledAt.millisecondsSinceEpoch,
      });
      return unit;
    });
    await _refresh();
    return result;
  }

  @override
  Stream<ActiveOccurrence?> watch() async* {
    final ActiveOccurrence? current = (await read()).getOrElse((_) => null);
    _lastEmitted = current;
    yield current;
    yield* _changes.stream;
  }

  @override
  Future<Either<Failure, Unit>> snooze({
    required Prayer prayer,
    required DateTime scheduledAt,
  }) => _command('snoozeAlarm', prayer, scheduledAt);

  @override
  Future<Either<Failure, Unit>> stopRing({
    required Prayer prayer,
    required DateTime scheduledAt,
  }) => _command('stopRing', prayer, scheduledAt);

  @override
  Future<Either<Failure, Unit>> holdForChallenge({
    required Prayer prayer,
    required DateTime scheduledAt,
  }) => _command('holdForChallenge', prayer, scheduledAt);

  @override
  Future<Either<Failure, Unit>> leaveChallenge({
    required Prayer prayer,
    required DateTime scheduledAt,
  }) => _command('leaveChallenge', prayer, scheduledAt);

  @override
  Future<Either<Failure, List<FinishedAlarm>>> takeFinished() =>
      _guard(() async {
        final List<Object?> raw =
            await _channel.invokeListMethod<Object?>('takeFinishedAlarms') ??
            const <Object?>[];
        return <FinishedAlarm>[
          for (final Object? entry in raw)
            if (entry is Map<Object?, Object?>) ?parseFinishedAlarm(entry),
        ];
      });

  Future<Either<Failure, Unit>> _command(
    String method,
    Prayer prayer,
    DateTime scheduledAt,
  ) async {
    final result = await _guard(() async {
      await _channel.invokeMethod<void>(method, <String, Object?>{
        'prayer': prayer.name,
        'scheduledAtEpochMillis': scheduledAt.millisecondsSinceEpoch,
      });
      return unit;
    });
    await _refresh();
    return result;
  }

  void _startPolling() {
    _poll = Timer.periodic(pollInterval, (_) => unawaited(_refresh()));
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  Future<void> _refresh() async {
    if (!_changes.hasListener) return;
    final result = await read();
    result.fold((_) {}, (ActiveOccurrence? current) {
      if (current != _lastEmitted) {
        _lastEmitted = current;
        _changes.add(current);
      }
    });
  }

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Right(await action());
    } on PlatformException catch (error) {
      return Left(Failure.platform(message: error.message ?? error.code));
    } on MissingPluginException catch (error) {
      return Left(
        Failure.platform(message: error.message ?? 'No alarm channel'),
      );
    } catch (_) {
      // A malformed answer must not stop the alarm from being shown.
      return const Left(
        Failure.unexpected(message: 'Unexpected alarm platform failure'),
      );
    }
  }
}
