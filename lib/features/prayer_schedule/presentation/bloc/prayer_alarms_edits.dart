import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/rules/offset_steps.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fpdart/fpdart.dart';

/// The single changes the alarm sheet can make.
extension PrayerAlarmsEdits on PrayerAlarmsCubit {
  /// Back to a time relative to the adhan: the stored one if it was relative,
  /// else at the adhan.
  void useAdhanTiming(Prayer prayer) {
    final PrayerAlarm alarm = state.alarmOf(prayer);
    if (alarm.timing is RelativeToAdhan) return;
    final AlarmTiming stored =
        state.board?.alarms
            .firstWhere((PrayerAlarm a) => a.prayer == prayer)
            .timing ??
        AlarmTiming.atAdhan;
    // The stored value may be a v1.0 offset, which must come back unchanged.
    edit(
      alarm.withLegacyTiming(
        stored is RelativeToAdhan ? stored : AlarmTiming.atAdhan,
      ),
    );
  }

  void useFixedTime(Prayer prayer, {required int hour, required int minute}) =>
      _apply(
        state
            .alarmOf(prayer)
            .withTiming(AlarmTiming.fixed(hour: hour, minute: minute)),
      );

  void setDirection(Prayer prayer, AdhanOffsetDirection direction) {
    final PrayerAlarm alarm = state.alarmOf(prayer);
    final AlarmTiming timing = alarm.timing;
    if (timing is RelativeToAdhan && timing.direction == direction) return;
    _apply(alarm.withTiming(withDirection(timing, direction)));
  }

  void stepOffset(Prayer prayer, {required bool up}) {
    final PrayerAlarm alarm = state.alarmOf(prayer);
    final AlarmTiming timing = alarm.timing;
    if (timing is! RelativeToAdhan) return;
    final int minutes = up
        ? higherOffset(timing.minutes)
        : lowerOffset(timing.minutes);
    if (minutes == timing.minutes) return;
    _apply(alarm.withTiming(timing.copyWith(minutes: minutes)));
  }

  void setStrictness(Prayer prayer, AlarmStrictness strictness) =>
      _apply(state.alarmOf(prayer).withStrictness(strictness));

  void setChallenge(Prayer prayer, AlarmChallenge challenge) =>
      _apply(state.alarmOf(prayer).withChallenge(challenge));

  void _apply(Either<Failure, PrayerAlarm> changed) =>
      changed.fold(report, edit);
}
