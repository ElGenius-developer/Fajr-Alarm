import 'package:freezed_annotation/freezed_annotation.dart';

part 'alarm_timing.freezed.dart';

/// Direction of an alarm relative to the adhan.
enum AdhanOffsetDirection { before, at, after }

/// When a prayer alarm fires: relative to the adhan, or at a fixed clock time.
@freezed
sealed class AlarmTiming with _$AlarmTiming {
  const AlarmTiming._();

  const factory AlarmTiming.relative({
    required AdhanOffsetDirection direction,
    @Default(0) int minutes,
  }) = RelativeToAdhan;

  const factory AlarmTiming.fixed({required int hour, required int minute}) =
      FixedTime;

  static const AlarmTiming atAdhan = AlarmTiming.relative(
    direction: AdhanOffsetDirection.at,
  );

  static const int minOffsetMinutes = 5;
  static const int maxOffsetMinutes = 60;
  static const int offsetStepMinutes = 5;

  /// Whether this timing satisfies the v1.1 rules: offsets of 5 to 60 minutes
  /// in steps of 5 (none for `at`), and a real clock time for fixed alarms.
  bool get isSupported => switch (this) {
    RelativeToAdhan(:final direction, :final minutes) =>
      direction == AdhanOffsetDirection.at
          ? minutes == 0
          : minutes >= minOffsetMinutes &&
                minutes <= maxOffsetMinutes &&
                minutes % offsetStepMinutes == 0,
    FixedTime(:final hour, :final minute) =>
      hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59,
  };
}
