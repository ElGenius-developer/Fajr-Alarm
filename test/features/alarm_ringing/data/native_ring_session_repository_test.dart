import 'package:fajr_alarm/features/alarm_ringing/data/repositories/native_ring_session_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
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
  Object? dueAnswer;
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
    dueAnswer = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call);
          return switch (call.method) {
            'getActiveAlarm' => activeAnswer,
            'takeFinishedAlarms' => finishedAnswer,
            'getActiveAlarms' => dueAnswer,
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

  Map<String, Object?> member(String prayer) => <String, Object?>{
    'prayer': prayer,
    'scheduledAtEpochMillis': at.millisecondsSinceEpoch,
    'strictness': 'light',
  };

  test('reads every due occurrence with its members', () async {
    dueAnswer = <Object?>[
      <String, Object?>{
        ...snoozed(),
        'snoozeUsed': true,
        'merged': <Object?>[member('maghrib'), member('unknown')],
      },
      <String, Object?>{'prayer': 'unknown'},
    ];

    final due = (await repository.readDue()).getOrElse((_) => []);

    expect(due.single.prayer, Prayer.asr);
    expect(due.single.snoozeUsed, isTrue);
    expect(due.single.merged, [
      DueOccurrence(
        prayer: Prayer.maghrib,
        scheduledAt: at,
        strictness: AlarmStrictness.light,
      ),
    ]);
  });

  test('an answer without merge keys has nothing merged', () async {
    activeAnswer = snoozed();

    final active = (await repository.read()).getOrElse((_) => null);

    expect(active?.snoozeUsed, isFalse);
    expect(active?.merged, isEmpty);
  });

  test('watchers are told when a member joins the alarm', () async {
    activeAnswer = snoozed();
    final values = <ActiveOccurrence?>[];
    final subscription = repository.watch().listen(values.add);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    activeAnswer = <String, Object?>{
      ...snoozed(),
      'merged': <Object?>[member('maghrib')],
    };
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await subscription.cancel();

    expect(values.map((a) => a?.merged.length), [0, 1]);
  });

  test('absorbing names both the member and its lead', () async {
    await repository.absorb(
      member: DueOccurrence(
        prayer: Prayer.maghrib,
        scheduledAt: at,
        strictness: AlarmStrictness.light,
      ),
      lead: DueOccurrence(
        prayer: Prayer.asr,
        scheduledAt: at,
        strictness: AlarmStrictness.medium,
      ),
    );

    final call = calls.firstWhere((c) => c.method == 'absorbAlarm');
    expect(call.arguments, <String, Object?>{
      'prayer': 'maghrib',
      'scheduledAtEpochMillis': at.millisecondsSinceEpoch,
      'strictness': 'light',
      'leadPrayer': 'asr',
      'leadScheduledAtEpochMillis': at.millisecondsSinceEpoch,
    });
  });

  test('a platform error while reading due alarms is a failure', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          throw PlatformException(code: 'BROKEN');
        });

    expect((await repository.readDue()).isLeft(), isTrue);
  });
}
