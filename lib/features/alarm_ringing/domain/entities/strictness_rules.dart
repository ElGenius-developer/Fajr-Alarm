import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';

/// The FR-8.1 table. Native code applies the timers; this is what the app
/// shows and locks.
extension StrictnessRules on AlarmStrictness {
  bool get isStrict => this == AlarmStrictness.strict;

  bool get hasChallenge => this != AlarmStrictness.light;

  bool get pinsScreen => isStrict;

  bool get hasEmergencyOverride => isStrict;

  /// Whether it cannot be turned off or edited while ringing or snoozed.
  bool get isLockedWhileActive => this != AlarmStrictness.light;

  /// Null when rings are not counted.
  int? get maxRings => this == AlarmStrictness.medium ? 3 : null;
}
