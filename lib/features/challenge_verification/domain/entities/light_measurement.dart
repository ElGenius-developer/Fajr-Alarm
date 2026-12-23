import 'package:freezed_annotation/freezed_annotation.dart';

part 'light_measurement.freezed.dart';

/// What a Light Check measured and whether it was enough.
@freezed
sealed class LightMeasurement with _$LightMeasurement {
  const factory LightMeasurement({
    required double medianLuma,

    /// Share (0-1) of frame cells that are lit.
    required double litCellShare,
    required bool passed,
  }) = _LightMeasurement;
}
