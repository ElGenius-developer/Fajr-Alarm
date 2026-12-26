import 'package:fajr_alarm/core/router/alarm_locations.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final at = DateTime(2026, 5, 6, 12);
  final members = <DueOccurrence>[
    DueOccurrence(
      prayer: Prayer.asr,
      scheduledAt: at,
      strictness: AlarmStrictness.light,
    ),
    DueOccurrence(
      prayer: Prayer.maghrib,
      scheduledAt: at,
      strictness: AlarmStrictness.medium,
    ),
  ];

  test('the ringing location carries the merged alarms', () {
    final location = alarmRingingLocation(
      AlarmTrigger(isDryRun: false, snoozeUsed: false, merged: members),
      remainingOverrides: 3,
    );

    expect(alarmOfLocation(Uri.parse(location)).merged, members);
  });

  test('the challenge and light check locations carry them too', () {
    final challenge = challengeLocation(
      ActiveOccurrence(
        prayer: Prayer.dhuhr,
        scheduledAt: at,
        strictness: AlarmStrictness.strict,
        state: ActiveAlarmState.ringing,
        merged: members,
      ),
    );
    final next =
        '${AppRoutes.lightCheck}?${occurrenceQuery(Uri.parse(challenge))}';

    expect(mergedOfLocation(Uri.parse(next)), members);
  });

  test('a malformed merged entry is ignored', () {
    final ms = at.millisecondsSinceEpoch;

    final merged = mergedOfLocation(
      Uri.parse(
        '/alarm-ringing?merged=,x,asr:abc:light,nope:$ms:light,asr:$ms:loud,'
        'asr:-1:light,asr:99999999999999999:light,asr:$ms:light:extra,'
        'maghrib:$ms:medium',
      ),
    );

    expect(merged, [members.last]);
  });
}
