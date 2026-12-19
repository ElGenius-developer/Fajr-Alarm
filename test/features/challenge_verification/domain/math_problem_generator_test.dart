import 'dart:math';

import 'package:fajr_alarm/features/challenge_verification/domain/entities/math_problem.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/math_problem_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const int seeds = 300;
  const int problemsPerSeed = 40;

  List<MathProblem> generate(int seed) {
    final MathProblemGenerator generator = MathProblemGenerator(Random(seed));
    final List<MathProblem> problems = <MathProblem>[];
    MathProblem? previous;
    for (int i = 0; i < problemsPerSeed; i++) {
      previous = generator.next(previous: previous);
      problems.add(previous);
    }
    return problems;
  }

  Iterable<MathProblem> allProblems() sync* {
    for (int seed = 0; seed < seeds; seed++) {
      yield* generate(seed);
    }
  }

  test('operands are always two-digit numbers', () {
    for (final MathProblem p in allProblems()) {
      expect(p.left, inInclusiveRange(10, 99), reason: '$p');
      expect(p.right, inInclusiveRange(10, 99), reason: '$p');
    }
  });

  test('every addition carries out of the units column', () {
    final Iterable<MathProblem> additions = allProblems().where(
      (MathProblem p) => p.operation == MathOperation.add,
    );
    expect(additions, isNotEmpty);
    for (final MathProblem p in additions) {
      expect(
        p.left % 10 + p.right % 10,
        greaterThanOrEqualTo(10),
        reason: '$p',
      );
    }
  });

  test('every subtraction borrows from the tens column', () {
    final Iterable<MathProblem> subtractions = allProblems().where(
      (MathProblem p) => p.operation == MathOperation.subtract,
    );
    expect(subtractions, isNotEmpty);
    for (final MathProblem p in subtractions) {
      expect(p.left % 10, lessThan(p.right % 10), reason: '$p');
    }
  });

  test('the answer is always a positive number', () {
    for (final MathProblem p in allProblems()) {
      expect(p.answer, greaterThan(0), reason: '$p');
    }
  });

  test('a problem never repeats the one right before it', () {
    for (int seed = 0; seed < seeds; seed++) {
      final List<MathProblem> problems = generate(seed);
      for (int i = 1; i < problems.length; i++) {
        expect(problems[i], isNot(problems[i - 1]), reason: 'seed $seed');
      }
    }
  });

  test('the same seed produces the same problems', () {
    expect(generate(7), generate(7));
  });

  test('both operations show up', () {
    final Set<MathOperation> seen = generate(1).map((p) => p.operation).toSet();
    expect(seen, MathOperation.values.toSet());
  });
}
