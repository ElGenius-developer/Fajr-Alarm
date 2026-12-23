import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/light_measurement.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'light_check_state.freezed.dart';

@freezed
sealed class LightCheckState with _$LightCheckState {
  const LightCheckState._();

  const factory LightCheckState.initial() = LightCheckInitial;

  const factory LightCheckState.measuring({@Default(0) int failedCount}) =
      LightCheckMeasuring;

  const factory LightCheckState.passed(LightMeasurement measurement) =
      LightCheckPassed;

  const factory LightCheckState.failed({
    required int count,
    required LightMeasurement measurement,
    @Default(false) bool isRinging,
  }) = LightCheckFailed;

  /// The camera gave no usable frames: permission, hardware or timeout.
  const factory LightCheckState.unavailable({
    required Failure failure,
    @Default(0) int failedCount,
    @Default(false) bool isRinging,
  }) = LightCheckUnavailable;

  static const int failuresBeforeFullChallenge = 2;

  bool get offersFullChallenge => switch (this) {
    LightCheckInitial() || LightCheckPassed() => false,
    LightCheckMeasuring(:final failedCount) =>
      failedCount >= failuresBeforeFullChallenge,
    LightCheckFailed(:final count, :final isRinging) =>
      isRinging || count >= failuresBeforeFullChallenge,
    LightCheckUnavailable() => true,
  };

  /// A ringing alarm allows no new attempt.
  bool get canRetry => switch (this) {
    LightCheckFailed(:final isRinging) => !isRinging,
    LightCheckUnavailable(:final isRinging) => !isRinging,
    _ => false,
  };
}
