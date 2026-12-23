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
  }) = LightCheckFailed;

  /// The camera gave no usable frames: permission, hardware or timeout.
  const factory LightCheckState.unavailable({
    required Failure failure,
    @Default(0) int failedCount,
  }) = LightCheckUnavailable;

  static const int failuresBeforeFullChallenge = 2;

  bool get offersFullChallenge => switch (this) {
    LightCheckInitial() || LightCheckPassed() => false,
    LightCheckMeasuring(:final failedCount) =>
      failedCount >= failuresBeforeFullChallenge,
    LightCheckFailed(:final count) => count >= failuresBeforeFullChallenge,
    LightCheckUnavailable() => true,
  };
}
