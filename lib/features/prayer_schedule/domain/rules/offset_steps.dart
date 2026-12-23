import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';

const int _defaultOffsetMinutes = 15;

int _inRange(int minutes) =>
    minutes.clamp(AlarmTiming.minOffsetMinutes, AlarmTiming.maxOffsetMinutes);

/// Next supported offset below [minutes], also for a v1.0 value outside the set.
int lowerOffset(int minutes) => _inRange(
  (minutes - 1) ~/
      AlarmTiming.offsetStepMinutes *
      AlarmTiming.offsetStepMinutes,
);

/// Next supported offset above [minutes], also for a v1.0 value outside the set.
int higherOffset(int minutes) => _inRange(
  (minutes ~/ AlarmTiming.offsetStepMinutes + 1) *
      AlarmTiming.offsetStepMinutes,
);

/// [current] moved to [direction], keeping its minutes where the rules allow.
AlarmTiming withDirection(AlarmTiming current, AdhanOffsetDirection direction) {
  if (direction == AdhanOffsetDirection.at) {
    return AlarmTiming.atAdhan;
  }
  final int minutes = switch (current) {
    RelativeToAdhan(:final minutes) when minutes > 0 => minutes,
    _ => _defaultOffsetMinutes,
  };
  final int rounded =
      minutes ~/ AlarmTiming.offsetStepMinutes * AlarmTiming.offsetStepMinutes;
  return AlarmTiming.relative(direction: direction, minutes: _inRange(rounded));
}
