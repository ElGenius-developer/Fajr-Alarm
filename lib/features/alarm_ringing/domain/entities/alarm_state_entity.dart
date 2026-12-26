import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_status.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'alarm_state_entity.freezed.dart';

/// Immutable domain entity representing the current alarm state.
@freezed
abstract class AlarmStateEntity with _$AlarmStateEntity {
  const factory AlarmStateEntity({
    required AlarmStatus status,
    DateTime? scheduledAt,
    @Default(Prayer.fajr) Prayer prayer,
    @Default(AlarmStrictness.strict) AlarmStrictness strictness,
    @Default(false) bool isDryRun,
    @Default(false) bool snoozeUsed,
    @Default(3) int remainingEmergencyOverrides,
    @Default(0) int relentlessCycleCount,
    @Default(<DueOccurrence>[]) List<DueOccurrence> merged,
  }) = _AlarmStateEntity;
}
