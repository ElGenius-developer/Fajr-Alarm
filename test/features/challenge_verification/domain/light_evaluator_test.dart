import 'package:fajr_alarm/features/challenge_verification/domain/entities/light_measurement.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/light_thresholds.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/luma_grid.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/light_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/light_fakes.dart';

void main() {
  const LightEvaluator evaluator = LightEvaluator();

  LightMeasurement measure(LumaGrid grid) =>
      evaluator.evaluate(<LumaGrid>[grid]);

  test('passes an evenly lit frame and reports what it measured', () {
    final LightMeasurement result = measure(flatGrid(120));

    expect(result.passed, isTrue);
    expect(result.medianLuma, 120);
    expect(result.litCellShare, 1);
  });

  test('fails a dark frame', () {
    final LightMeasurement result = measure(flatGrid(12));

    expect(result.passed, isFalse);
    expect(result.litCellShare, 0);
  });

  test('fails one bright spot in a dark frame', () {
    final LightMeasurement result = measure(
      gridOf((int x, int y) => x < 10 && y < 10 ? 255 : 8),
    );

    expect(result.passed, isFalse);
    expect(result.medianLuma, 8);
    expect(result.litCellShare, 1 / 16);
  });

  test('fails when the median is bright but too few cells are lit', () {
    final LightMeasurement result = measure(
      gridOf((int x, int y) => y < 20 || (y < 30 && x < 20) ? 200 : 5),
    );

    expect(result.medianLuma, 200);
    expect(result.litCellShare, 10 / 16);
    expect(result.passed, isFalse);
  });

  test('passes with 12 of 16 cells lit', () {
    final LightMeasurement result = measure(
      gridOf((int x, int y) => y < 30 ? 90 : 5),
    );

    expect(result.litCellShare, 12 / 16);
    expect(result.passed, isTrue);
  });

  for (final (int value, bool passes) in <(int, bool)>[
    (59, false),
    (60, true),
  ]) {
    test('a flat frame of luma $value passes: $passes', () {
      expect(measure(flatGrid(value)).passed, passes);
    });
  }

  for (final (int value, double share) in <(int, double)>[(39, 0), (40, 1)]) {
    test('cells of luma $value count as lit share $share', () {
      expect(measure(flatGrid(value)).litCellShare, share);
    });
  }

  test('ignores a single odd frame among the evaluated frames', () {
    final LightMeasurement result = evaluator.evaluate(<LumaGrid>[
      flatGrid(10),
      flatGrid(10),
      flatGrid(10),
      flatGrid(10),
      flatGrid(250),
    ]);

    expect(result.passed, isFalse);
    expect(result.medianLuma, 10);
  });

  test('uses the injected thresholds', () {
    const LightEvaluator strict = LightEvaluator(
      LightThresholds(minMedianLuma: 130),
    );

    expect(strict.evaluate(<LumaGrid>[flatGrid(120)]).passed, isFalse);
  });
}
