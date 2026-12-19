import 'dart:math';

import 'package:fajr_alarm/features/challenge_verification/domain/entities/math_problem.dart';

/// Builds Standing Math Challenge problems: two 2-digit numbers, always with
/// a carry (addition) or a borrow (subtraction), and a positive result.
class MathProblemGenerator {
  const MathProblemGenerator(this._random);

  final Random _random;

  /// A new problem that differs from [previous].
  MathProblem next({MathProblem? previous}) {
    MathProblem problem;
    do {
      problem = _random.nextBool() ? _addition() : _subtraction();
    } while (problem == previous);
    return problem;
  }

  MathProblem _addition() {
    final int unitsLeft = _between(1, 9);
    final int unitsRight = _between(10 - unitsLeft, 9);
    return MathProblem(
      left: _between(1, 9) * 10 + unitsLeft,
      right: _between(1, 9) * 10 + unitsRight,
      operation: MathOperation.add,
    );
  }

  MathProblem _subtraction() {
    final int unitsLeft = _between(0, 8);
    final int unitsRight = _between(unitsLeft + 1, 9);
    final int tensLeft = _between(2, 9);
    final int tensRight = _between(1, tensLeft - 1);
    return MathProblem(
      left: tensLeft * 10 + unitsLeft,
      right: tensRight * 10 + unitsRight,
      operation: MathOperation.subtract,
    );
  }

  int _between(int min, int max) => min + _random.nextInt(max - min + 1);
}
