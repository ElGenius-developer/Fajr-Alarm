import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

PrayerAlarm valid(Either<Failure, PrayerAlarm> result) =>
    result.getOrElse((f) => throw StateError('expected a valid alarm: $f'));

void expectRejected(Either<Failure, PrayerAlarm> result) {
  result.fold(
    (f) => expect(f, isA<ValidationFailure>()),
    (a) => fail('expected a rejection but got $a'),
  );
}

void main() {
  group('new-install defaults', () {
    test('Fajr is on, strict, at the adhan, with the photo challenge', () {
      final alarm = PrayerAlarm.defaultFor(Prayer.fajr);

      expect(alarm.isEnabled, isTrue);
      expect(alarm.strictness, AlarmStrictness.strict);
      expect(alarm.challenge, AlarmChallenge.photo);
      expect(alarm.timing, AlarmTiming.atAdhan);
    });

    for (final prayer in Prayer.values.where((p) => p != Prayer.fajr)) {
      test('${prayer.name} is off, at the adhan, light, no challenge', () {
        final alarm = PrayerAlarm.defaultFor(prayer);

        expect(alarm.isEnabled, isFalse);
        expect(alarm.strictness, AlarmStrictness.light);
        expect(alarm.challenge, isNull);
        expect(alarm.timing, AlarmTiming.atAdhan);
      });
    }
  });

  group('Fajr rules', () {
    test('a Fajr alarm cannot be medium or light', () {
      for (final level in [AlarmStrictness.medium, AlarmStrictness.light]) {
        expectRejected(
          PrayerAlarm.create(
            prayer: Prayer.fajr,
            isEnabled: true,
            timing: AlarmTiming.atAdhan,
            strictness: level,
            challenge: level == AlarmStrictness.light
                ? null
                : AlarmChallenge.photo,
          ),
        );
      }
    });

    test('lowering Fajr strictness is rejected', () {
      expectRejected(
        PrayerAlarm.defaultFor(Prayer.fajr)
            .withStrictness(AlarmStrictness.light),
      );
    });

    test('Fajr rejects the math challenge but takes barcode', () {
      expectRejected(
        PrayerAlarm.defaultFor(Prayer.fajr).withChallenge(AlarmChallenge.math),
      );
      final barcode = valid(
        PrayerAlarm.defaultFor(Prayer.fajr)
            .withChallenge(AlarmChallenge.barcode),
      );
      expect(barcode.challenge, AlarmChallenge.barcode);
    });

    test('Fajr cannot be built without a challenge', () {
      expectRejected(
        PrayerAlarm.create(
          prayer: Prayer.fajr,
          isEnabled: true,
          timing: AlarmTiming.atAdhan,
          strictness: AlarmStrictness.strict,
        ),
      );
    });
  });

  group('strictness and challenge', () {
    test('a light alarm cannot carry a challenge', () {
      expectRejected(
        PrayerAlarm.create(
          prayer: Prayer.asr,
          isEnabled: true,
          timing: AlarmTiming.atAdhan,
          strictness: AlarmStrictness.light,
          challenge: AlarmChallenge.photo,
        ),
      );
      expectRejected(
        PrayerAlarm.defaultFor(Prayer.asr).withChallenge(AlarmChallenge.photo),
      );
    });

    test('a strict or medium alarm cannot be built without a challenge', () {
      for (final level in [AlarmStrictness.strict, AlarmStrictness.medium]) {
        expectRejected(
          PrayerAlarm.create(
            prayer: Prayer.asr,
            isEnabled: true,
            timing: AlarmTiming.atAdhan,
            strictness: level,
          ),
        );
      }
    });

    test('raising from light with no choice gives the backup challenge', () {
      final raised = valid(
        PrayerAlarm.defaultFor(Prayer.maghrib)
            .withStrictness(AlarmStrictness.medium),
      );

      expect(raised.strictness, AlarmStrictness.medium);
      expect(raised.challenge, AlarmChallenge.backup);
      expect(AlarmChallenge.backup, AlarmChallenge.math);
    });

    test('raising from light with a choice keeps that choice', () {
      final raised = valid(
        PrayerAlarm.defaultFor(Prayer.maghrib).withStrictness(
          AlarmStrictness.strict,
          challenge: AlarmChallenge.photo,
        ),
      );

      expect(raised.challenge, AlarmChallenge.photo);
    });

    test('moving between strict and medium keeps the chosen challenge', () {
      final strict = valid(
        PrayerAlarm.defaultFor(Prayer.isha).withStrictness(
          AlarmStrictness.strict,
          challenge: AlarmChallenge.barcode,
        ),
      );

      final medium = valid(strict.withStrictness(AlarmStrictness.medium));

      expect(medium.challenge, AlarmChallenge.barcode);
    });

    test('lowering to light drops the challenge', () {
      final medium = valid(
        PrayerAlarm.defaultFor(Prayer.isha)
            .withStrictness(AlarmStrictness.medium),
      );

      final light = valid(medium.withStrictness(AlarmStrictness.light));

      expect(light.challenge, isNull);
    });

    test('lowering to light while naming a challenge is rejected', () {
      expectRejected(
        PrayerAlarm.defaultFor(Prayer.isha).withStrictness(
          AlarmStrictness.light,
          challenge: AlarmChallenge.photo,
        ),
      );
    });
  });

  group('timing', () {
    PrayerAlarm dhuhr() => PrayerAlarm.defaultFor(Prayer.dhuhr);

    test('offsets from 5 to 60 minutes in steps of 5 are accepted', () {
      for (final minutes in [5, 15, 30, 60]) {
        final alarm = valid(
          dhuhr().withTiming(
            AlarmTiming.relative(
              direction: AdhanOffsetDirection.before,
              minutes: minutes,
            ),
          ),
        );
        expect(alarm.timing.isSupported, isTrue);
      }
    });

    test('offsets outside 5 to 60 or off the 5-minute step are rejected', () {
      for (final minutes in [0, 3, 7, 65, -5]) {
        expectRejected(
          dhuhr().withTiming(
            AlarmTiming.relative(
              direction: AdhanOffsetDirection.after,
              minutes: minutes,
            ),
          ),
        );
      }
    });

    test('a fixed time must be a real clock time', () {
      expectRejected(
        dhuhr().withTiming(const AlarmTiming.fixed(hour: 24, minute: 0)),
      );
      expectRejected(
        dhuhr().withTiming(const AlarmTiming.fixed(hour: 5, minute: 60)),
      );
      final ok = valid(
        dhuhr().withTiming(const AlarmTiming.fixed(hour: 23, minute: 59)),
      );
      expect(ok.timing, const AlarmTiming.fixed(hour: 23, minute: 59));
    });

    test('a migrated Fajr offset outside the new set is kept unchanged', () {
      const legacy = AlarmTiming.relative(
        direction: AdhanOffsetDirection.after,
        minutes: 90,
      );
      final migrated = PrayerAlarm.defaultFor(Prayer.fajr)
          .withLegacyTiming(legacy);

      expect(valid(migrated.withTiming(legacy)).timing, legacy);
      expectRejected(
        migrated.withTiming(
          const AlarmTiming.relative(
            direction: AdhanOffsetDirection.after,
            minutes: 91,
          ),
        ),
      );
    });

    test('restoring a stored alarm does not reject an old offset', () {
      final restored = PrayerAlarm.restore(
        prayer: Prayer.fajr,
        isEnabled: true,
        timing: const AlarmTiming.relative(
          direction: AdhanOffsetDirection.before,
          minutes: 1,
        ),
        strictness: AlarmStrictness.strict,
        challenge: AlarmChallenge.photo,
      );

      expect(restored.isRight(), isTrue);
    });

    test('create rejects an offset that restore would accept', () {
      expectRejected(
        PrayerAlarm.create(
          prayer: Prayer.fajr,
          isEnabled: true,
          timing: const AlarmTiming.relative(
            direction: AdhanOffsetDirection.before,
            minutes: 1,
          ),
          strictness: AlarmStrictness.strict,
          challenge: AlarmChallenge.photo,
        ),
      );
    });
  });

  test('changing a field returns a new alarm and leaves the original', () {
    final original = PrayerAlarm.defaultFor(Prayer.asr);

    final enabled = original.withEnabled(isEnabled: true);

    expect(original.isEnabled, isFalse);
    expect(enabled.isEnabled, isTrue);
    expect(enabled, isNot(original));
  });
}
