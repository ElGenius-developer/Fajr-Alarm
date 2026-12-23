import 'package:fajr_alarm/features/alarm_ringing/data/repositories/native_ring_session_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.elgenius.fajralarm/alarm_platform');
  final at = DateTime(2026, 5, 6, 15, 20);
  late List<MethodCall> calls;
  Object? activeAnswer;
  Object? finishedAnswer;
  late NativeRingSessionRepository repository;

  Map<String, Object?> snoozed() => <String, Object?>{
    'prayer': 'asr',
    'scheduledAtEpochMillis': at.millisecondsSinceEpoch,
    'strictness': 'medium',
    'state': 'snoozed',
    'nextRingAtEpochMillis': at.millisecondsSinceEpoch + 300000,
    'ringsUsed': 2,
    'isDryRun': false,
  };

  setUp(() {
    calls = <MethodCall>[];
    activeAnswer = null;
    finishedAnswer = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call);
          return switch (call.method) {
            'getActiveAlarm' => activeAnswer,
            'takeFinishedAlarms' => finishedAnswer,
            _ => null,
          };
        });
    repository = NativeRingSessionRepository(
      pollInterval: const Duration(milliseconds: 10),
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('reads the snoozed occurrence held natively', () async {
    activeAnswer = snoozed();

    final active = (await repository.read()).getOrElse((_) => null);

    expect(active?.prayer, Prayer.asr);
    expect(active?.strictness, AlarmStrictness.medium);
    expect(active?.state, ActiveAlarmState.snoozed);
    expect(active?.nextRingAt, at.add(const Duration(minutes: 5)));
    expect(active?.ringsUsed, 2);
  });

  test('watchers get the current value and later native changes', () async {
    final values = <ActiveOccurrence?>[];
    final subscription = repository.watch().listen(values.add);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    activeAnswer = snoozed();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await subscription.cancel();

    expect(values.first, isNull);
    expect(values.last?.prayer, Prayer.asr);
    expect(values, hasLength(2));
  });

  test('a command names the occurrence', () async {
    await repository.snooze(prayer: Prayer.asr, scheduledAt: at);

    final call = calls.firstWhere((c) => c.method == 'snoozeAlarm');
    expect(call.arguments, <String, Object?>{
      'prayer': 'asr',
      'scheduledAtEpochMillis': at.millisecondsSinceEpoch,
    });
  });

  test('takes the occurrences native code finished', () async {
    finishedAnswer = <Object?>[
      <String, Object?>{
        'prayer': 'isha',
        'scheduledAtEpochMillis': at.millisecondsSinceEpoch,
        'outcome': 'missed',
        'atEpochMillis': at.millisecondsSinceEpoch + 1,
      },
      <String, Object?>{'prayer': 'unknown'},
    ];

    final finished = (await repository.takeFinished()).getOrElse((_) => []);

    expect(finished.single.prayer, Prayer.isha);
    expect(finished.single.outcome, AlarmOutcome.missed);
  });
}
