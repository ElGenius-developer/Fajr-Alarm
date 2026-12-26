import 'package:fajr_alarm/features/alarm_ringing/data/repositories/ring_session_active_alarm_source.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/active_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/session_fakes.dart';

void main() {
  final next = DateTime(2026, 5, 6, 15, 25);
  late FakeActiveAlarms activeAlarms;
  late List<String> actions;

  Future<ActiveAlarm?> card() => RingSessionActiveAlarmSource(
    activeAlarms: activeAlarms,
    onStartChallenge: (active) => actions.add('challenge'),
    onStop: (active) async => actions.add('stop'),
  ).watch().first;

  void snoozed(AlarmStrictness strictness) {
    activeAlarms.active = ActiveOccurrence(
      prayer: Prayer.asr,
      scheduledAt: DateTime(2026, 5, 6, 15, 20),
      strictness: strictness,
      state: ActiveAlarmState.snoozed,
      nextRingAt: next,
    );
  }

  setUp(() {
    activeAlarms = FakeActiveAlarms();
    actions = <String>[];
  });

  test('a snoozed medium alarm counts down and offers the challenge', () async {
    snoozed(AlarmStrictness.medium);

    final alarm = (await card())!;
    alarm.onStartChallenge!();

    expect(alarm.prayers, [Prayer.asr]);
    expect(alarm.phase, ActiveAlarmPhase.snoozed);
    expect(alarm.countdownEndsAt, next);
    expect(alarm.onStop, isNull);
    expect(actions, ['challenge']);
  });

  test('a light alarm offers Stop and no challenge', () async {
    snoozed(AlarmStrictness.light);

    final alarm = (await card())!;
    alarm.onStop!();

    expect(alarm.onStartChallenge, isNull);
    expect(actions, ['stop']);
  });

  test(
    'a light check is enough only while a challenge alarm snoozes',
    () async {
      final enough = <bool>[];
      for (final (strictness, state) in [
        (AlarmStrictness.strict, ActiveAlarmState.snoozed),
        (AlarmStrictness.medium, ActiveAlarmState.snoozed),
        (AlarmStrictness.medium, ActiveAlarmState.ringing),
        (AlarmStrictness.light, ActiveAlarmState.snoozed),
      ]) {
        activeAlarms.active = ActiveOccurrence(
          prayer: Prayer.asr,
          scheduledAt: DateTime(2026, 5, 6, 15, 20),
          strictness: strictness,
          state: state,
        );
        enough.add((await card())!.isLightCheckEnough);
      }

      expect(enough, [true, true, false, false]);
    },
  );

  test('the card of a merged alarm names every prayer in order', () async {
    activeAlarms.active = ActiveOccurrence(
      prayer: Prayer.asr,
      scheduledAt: DateTime(2026, 5, 6, 15, 20),
      strictness: AlarmStrictness.medium,
      state: ActiveAlarmState.ringing,
      merged: [
        DueOccurrence(
          prayer: Prayer.dhuhr,
          scheduledAt: DateTime(2026, 5, 6, 15, 10),
          strictness: AlarmStrictness.light,
        ),
      ],
    );

    final alarm = (await card())!;

    expect(alarm.prayers, [Prayer.dhuhr, Prayer.asr]);
  });

  test('there is no card when nothing is active', () async {
    expect(await card(), isNull);
  });
}
