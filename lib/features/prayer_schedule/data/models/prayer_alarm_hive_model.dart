import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_alarm_hive_type_ids.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fpdart/fpdart.dart';
import 'package:hive_ce/hive.dart';

/// Hive persistence model for [PrayerAlarm].
class PrayerAlarmHiveModel {
  const PrayerAlarmHiveModel({
    required this.prayerIndex,
    required this.isEnabled,
    required this.isFixedTime,
    required this.directionIndex,
    required this.offsetMinutes,
    required this.hour,
    required this.minute,
    required this.strictnessIndex,
    required this.challengeIndex,
  });

  factory PrayerAlarmHiveModel.fromDomain(PrayerAlarm alarm) {
    final AlarmTiming timing = alarm.timing;
    return PrayerAlarmHiveModel(
      prayerIndex: alarm.prayer.index,
      isEnabled: alarm.isEnabled,
      isFixedTime: timing is FixedTime,
      directionIndex: timing is RelativeToAdhan ? timing.direction.index : 0,
      offsetMinutes: timing is RelativeToAdhan ? timing.minutes : 0,
      hour: timing is FixedTime ? timing.hour : 0,
      minute: timing is FixedTime ? timing.minute : 0,
      strictnessIndex: alarm.strictness.index,
      challengeIndex: alarm.challenge?.index ?? noChallengeIndex,
    );
  }

  static const int noChallengeIndex = -1;

  final int prayerIndex;
  final bool isEnabled;
  final bool isFixedTime;
  final int directionIndex;
  final int offsetMinutes;
  final int hour;
  final int minute;
  final int strictnessIndex;
  final int challengeIndex;

  /// Rebuilds the alarm, or fails when an index or rule is no longer valid.
  Either<Failure, PrayerAlarm> toDomain() {
    if (!_inRange(prayerIndex, Prayer.values.length) ||
        !_inRange(directionIndex, AdhanOffsetDirection.values.length) ||
        !_inRange(strictnessIndex, AlarmStrictness.values.length) ||
        (challengeIndex != noChallengeIndex &&
            !_inRange(challengeIndex, AlarmChallenge.values.length))) {
      return Left(
        Failure.cache(message: 'Stored prayer alarm has an unknown value.'),
      );
    }
    return PrayerAlarm.restore(
      prayer: Prayer.values[prayerIndex],
      isEnabled: isEnabled,
      timing: isFixedTime
          ? AlarmTiming.fixed(hour: hour, minute: minute)
          : AlarmTiming.relative(
              direction: AdhanOffsetDirection.values[directionIndex],
              minutes: offsetMinutes,
            ),
      strictness: AlarmStrictness.values[strictnessIndex],
      challenge: challengeIndex == noChallengeIndex
          ? null
          : AlarmChallenge.values[challengeIndex],
    ).mapLeft(
      (Failure f) => Failure.cache(message: 'Stored prayer alarm is invalid.'),
    );
  }

  static bool _inRange(int index, int length) => index >= 0 && index < length;
}

/// Explicit [TypeAdapter] for [PrayerAlarmHiveModel].
class PrayerAlarmHiveAdapter extends TypeAdapter<PrayerAlarmHiveModel> {
  const PrayerAlarmHiveAdapter();

  @override
  int get typeId => PrayerAlarmHiveTypeIds.prayerAlarm;

  @override
  PrayerAlarmHiveModel read(BinaryReader reader) {
    final prayerIndex = reader.readInt();
    final isEnabled = reader.readBool();
    final isFixedTime = reader.readBool();
    final directionIndex = reader.readInt();
    final offsetMinutes = reader.readInt();
    final hour = reader.readInt();
    final minute = reader.readInt();
    final strictnessIndex = reader.readInt();
    final challengeIndex = reader.readInt();
    return PrayerAlarmHiveModel(
      prayerIndex: prayerIndex,
      isEnabled: isEnabled,
      isFixedTime: isFixedTime,
      directionIndex: directionIndex,
      offsetMinutes: offsetMinutes,
      hour: hour,
      minute: minute,
      strictnessIndex: strictnessIndex,
      challengeIndex: challengeIndex,
    );
  }

  @override
  void write(BinaryWriter writer, PrayerAlarmHiveModel obj) {
    writer
      ..writeInt(obj.prayerIndex)
      ..writeBool(obj.isEnabled)
      ..writeBool(obj.isFixedTime)
      ..writeInt(obj.directionIndex)
      ..writeInt(obj.offsetMinutes)
      ..writeInt(obj.hour)
      ..writeInt(obj.minute)
      ..writeInt(obj.strictnessIndex)
      ..writeInt(obj.challengeIndex);
  }
}
