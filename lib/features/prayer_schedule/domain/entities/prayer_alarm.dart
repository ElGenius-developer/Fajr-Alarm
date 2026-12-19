import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

/// One of the six prayer alarms. Instances can only be built through
/// [create], [restore] or [defaultFor], so every instance satisfies:
/// Fajr is strict with a photo or barcode challenge; light has no challenge;
/// strict and medium always have one.
@immutable
final class PrayerAlarm {
  const PrayerAlarm._({
    required this.prayer,
    required this.isEnabled,
    required this.timing,
    required this.strictness,
    required this.challenge,
  });

  final Prayer prayer;
  final bool isEnabled;
  final AlarmTiming timing;
  final AlarmStrictness strictness;

  /// Null exactly when [strictness] is [AlarmStrictness.light].
  final AlarmChallenge? challenge;

  /// New-install alarm: Fajr is on, strict, with the photo challenge;
  /// every other prayer is off, at the adhan, light.
  factory PrayerAlarm.defaultFor(Prayer prayer) {
    final bool isFajr = prayer == Prayer.fajr;
    return PrayerAlarm._(
      prayer: prayer,
      isEnabled: isFajr,
      timing: AlarmTiming.atAdhan,
      strictness: isFajr ? AlarmStrictness.strict : AlarmStrictness.light,
      challenge: isFajr ? AlarmChallenge.photo : null,
    );
  }

  /// Builds an alarm from user input, enforcing every rule including the
  /// supported offsets.
  static Either<Failure, PrayerAlarm> create({
    required Prayer prayer,
    required bool isEnabled,
    required AlarmTiming timing,
    required AlarmStrictness strictness,
    AlarmChallenge? challenge,
  }) {
    if (!timing.isSupported) {
      return const Left(
        Failure.validation(message: 'Alarm timing is not supported.'),
      );
    }
    return restore(
      prayer: prayer,
      isEnabled: isEnabled,
      timing: timing,
      strictness: strictness,
      challenge: challenge,
    );
  }

  /// Rebuilds a stored alarm. Enforces strictness and challenge rules but
  /// keeps the timing as-is, because a v1.0 Fajr offset outside the v1.1 set
  /// must survive migration unchanged.
  static Either<Failure, PrayerAlarm> restore({
    required Prayer prayer,
    required bool isEnabled,
    required AlarmTiming timing,
    required AlarmStrictness strictness,
    AlarmChallenge? challenge,
  }) {
    final Failure? violation = _challengeViolation(
      prayer,
      strictness,
      challenge,
    );
    if (violation != null) {
      return Left(violation);
    }
    return Right(
      PrayerAlarm._(
        prayer: prayer,
        isEnabled: isEnabled,
        timing: timing,
        strictness: strictness,
        challenge: challenge,
      ),
    );
  }

  PrayerAlarm withEnabled({required bool isEnabled}) => PrayerAlarm._(
    prayer: prayer,
    isEnabled: isEnabled,
    timing: timing,
    strictness: strictness,
    challenge: challenge,
  );

  /// Changes the timing. Rejected unless supported, except that re-submitting
  /// the current timing is always accepted so an old Fajr offset can stay.
  Either<Failure, PrayerAlarm> withTiming(AlarmTiming newTiming) {
    if (newTiming != timing && !newTiming.isSupported) {
      return const Left(
        Failure.validation(message: 'Alarm timing is not supported.'),
      );
    }
    return Right(withLegacyTiming(newTiming));
  }

  /// Sets a timing without range checks, for values that predate the v1.1
  /// offset rules (the v1.0 Fajr page).
  PrayerAlarm withLegacyTiming(AlarmTiming newTiming) => PrayerAlarm._(
    prayer: prayer,
    isEnabled: isEnabled,
    timing: newTiming,
    strictness: strictness,
    challenge: challenge,
  );

  /// Changes strictness. Light drops the challenge. Raising from light with
  /// no [challenge] gives [AlarmChallenge.backup]; otherwise the current
  /// challenge is kept unless [challenge] replaces it.
  Either<Failure, PrayerAlarm> withStrictness(
    AlarmStrictness newStrictness, {
    AlarmChallenge? challenge,
  }) {
    final AlarmChallenge? nextChallenge = newStrictness == AlarmStrictness.light
        ? challenge
        : challenge ?? this.challenge ?? AlarmChallenge.backup;
    return restore(
      prayer: prayer,
      isEnabled: isEnabled,
      timing: timing,
      strictness: newStrictness,
      challenge: nextChallenge,
    );
  }

  Either<Failure, PrayerAlarm> withChallenge(AlarmChallenge newChallenge) =>
      restore(
        prayer: prayer,
        isEnabled: isEnabled,
        timing: timing,
        strictness: strictness,
        challenge: newChallenge,
      );

  static Failure? _challengeViolation(
    Prayer prayer,
    AlarmStrictness strictness,
    AlarmChallenge? challenge,
  ) {
    if (prayer == Prayer.fajr && strictness != AlarmStrictness.strict) {
      return const Failure.validation(message: 'Fajr alarm must be strict.');
    }
    if (strictness == AlarmStrictness.light) {
      return challenge == null
          ? null
          : const Failure.validation(
              message: 'A light alarm has no challenge.',
            );
    }
    if (challenge == null) {
      return const Failure.validation(
        message: 'A strict or medium alarm needs a challenge.',
      );
    }
    if (prayer == Prayer.fajr && challenge == AlarmChallenge.math) {
      return const Failure.validation(
        message: 'Fajr challenge must be photo or barcode.',
      );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is PrayerAlarm &&
      other.prayer == prayer &&
      other.isEnabled == isEnabled &&
      other.timing == timing &&
      other.strictness == strictness &&
      other.challenge == challenge;

  @override
  int get hashCode =>
      Object.hash(prayer, isEnabled, timing, strictness, challenge);

  @override
  String toString() =>
      'PrayerAlarm($prayer, enabled: $isEnabled, $timing, $strictness, $challenge)';
}
