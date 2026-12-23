import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/rules/close_alarms_rule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

PlannedAlarmOccurrence at(Prayer prayer, DateTime time) =>
    PlannedAlarmOccurrence(
      prayer: prayer,
      scheduledAt: time,
      strictness: AlarmStrictness.light,
    );

void main() {
  test('alarms 14 minutes apart are close to each other', () {
    final close = prayersCloseTo(Prayer.asr, [
      at(Prayer.asr, DateTime(2026, 5, 2, 15, 30)),
      at(Prayer.maghrib, DateTime(2026, 5, 2, 15, 44)),
    ]);

    expect(close, [Prayer.maghrib]);
  });

  test('alarms exactly 15 minutes apart are not close', () {
    final close = prayersCloseTo(Prayer.asr, [
      at(Prayer.asr, DateTime(2026, 5, 2, 15, 30)),
      at(Prayer.maghrib, DateTime(2026, 5, 2, 15, 45)),
    ]);

    expect(close, isEmpty);
  });

  test('the same clock time on different days is not close', () {
    final close = prayersCloseTo(Prayer.asr, [
      at(Prayer.asr, DateTime(2026, 5, 2, 15, 30)),
      at(Prayer.maghrib, DateTime(2026, 5, 3, 15, 30)),
    ]);

    expect(close, isEmpty);
  });

  test('alarms on both sides of midnight are close', () {
    final close = prayersCloseTo(Prayer.fajr, [
      at(Prayer.isha, DateTime(2026, 5, 2, 23, 55)),
      at(Prayer.fajr, DateTime(2026, 5, 3, 0, 5)),
    ]);

    expect(close, [Prayer.isha]);
  });
}
