import 'dart:typed_data';

import 'package:fajr_alarm/features/challenge_verification/domain/entities/light_measurement.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/light_thresholds.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/luma_grid.dart';

/// Decides whether frames show light spread over the whole picture, so that a
/// single lamp or screen in a dark room does not pass.
class LightEvaluator {
  const LightEvaluator([this.thresholds = const LightThresholds()]);

  final LightThresholds thresholds;

  /// Judges the middle value of each measure across [frames], which must not be
  /// empty, so a flicker in one frame cannot decide the result.
  LightMeasurement evaluate(List<LumaGrid> frames) {
    final double medianLuma = _median(<double>[
      for (final LumaGrid frame in frames) _medianLuma(frame.samples),
    ]);
    final double litCellShare = _median(<double>[
      for (final LumaGrid frame in frames) _litCellShare(frame),
    ]);
    return LightMeasurement(
      medianLuma: medianLuma,
      litCellShare: litCellShare,
      passed:
          medianLuma >= thresholds.minMedianLuma &&
          litCellShare >= thresholds.minLitCellShare,
    );
  }

  double _medianLuma(Uint8List samples) =>
      _median(<double>[for (final int sample in samples) sample.toDouble()]);

  double _median(List<double> values) {
    final List<double> sorted = <double>[...values]..sort();
    final int middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle]
        : (sorted[middle - 1] + sorted[middle]) / 2;
  }

  double _litCellShare(LumaGrid frame) {
    final int cells = thresholds.gridColumns * thresholds.gridRows;
    final List<int> sums = List<int>.filled(cells, 0);
    final List<int> counts = List<int>.filled(cells, 0);
    for (int y = 0; y < frame.height; y++) {
      final int row = y * thresholds.gridRows ~/ frame.height;
      for (int x = 0; x < frame.width; x++) {
        final int column = x * thresholds.gridColumns ~/ frame.width;
        final int cell = row * thresholds.gridColumns + column;
        sums[cell] += frame.samples[y * frame.width + x];
        counts[cell]++;
      }
    }

    int lit = 0;
    int measured = 0;
    for (int cell = 0; cell < cells; cell++) {
      if (counts[cell] == 0) continue;
      measured++;
      if (sums[cell] >= thresholds.minLitCellLuma * counts[cell]) lit++;
    }
    return lit / measured;
  }
}
