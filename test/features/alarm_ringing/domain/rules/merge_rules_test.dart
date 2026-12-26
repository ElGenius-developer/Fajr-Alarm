import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/rules/merge_rules.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DueOccurrence due(
    Prayer prayer,
    AlarmStrictness strictness, {
    int minute = 0,
  }) => DueOccurrence(
    prayer: prayer,
    scheduledAt: DateTime(2026, 5, 6, 12, minute),
    strictness: strictness,
  );

  group('the lead of a group', () {
    test('is Fajr even against a later strict alarm', () {
      final fajr = due(Prayer.fajr, AlarmStrictness.strict);

      final lead = leadOf([
        due(Prayer.dhuhr, AlarmStrictness.strict, minute: 5),
        fajr,
      ]);

      expect(lead, fajr);
    });

    test('is the stricter alarm even when it came first', () {
      final medium = due(Prayer.dhuhr, AlarmStrictness.medium);

      final lead = leadOf([
        medium,
        due(Prayer.asr, AlarmStrictness.light, minute: 5),
      ]);

      expect(lead, medium);
    });

    test('is the later alarm when both are equally strict', () {
      final newer = due(Prayer.asr, AlarmStrictness.medium, minute: 5);

      final lead = leadOf([newer, due(Prayer.dhuhr, AlarmStrictness.medium)]);

      expect(lead, newer);
    });
  });

  group('while a challenge is open', () {
    final open = due(Prayer.dhuhr, AlarmStrictness.medium);

    test('Fajr waits for it to end', () {
      final fajr = due(Prayer.fajr, AlarmStrictness.strict, minute: 5);

      expect(outranks(fajr, open), isTrue);
    });

    test('a stricter alarm waits for it to end', () {
      final strict = due(Prayer.asr, AlarmStrictness.strict, minute: 5);

      expect(outranks(strict, open), isTrue);
    });

    test('an equally strict alarm merges into it', () {
      final medium = due(Prayer.asr, AlarmStrictness.medium, minute: 5);

      expect(outranks(medium, open), isFalse);
    });

    test('nothing makes an open Fajr challenge give way', () {
      final strict = due(Prayer.asr, AlarmStrictness.strict, minute: 5);

      expect(
        outranks(strict, due(Prayer.fajr, AlarmStrictness.strict)),
        isFalse,
      );
    });
  });

  test('a group names its prayers in the order their times came', () {
    final names = prayersInGroup(Prayer.dhuhr, DateTime(2026, 5, 6, 12), [
      due(Prayer.asr, AlarmStrictness.light, minute: 5),
    ]);

    expect(names, [Prayer.dhuhr, Prayer.asr]);
  });
}
