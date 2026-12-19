enum MathOperation { add, subtract }

/// A two-digit addition or subtraction the user solves while standing.
final class MathProblem {
  const MathProblem({
    required this.left,
    required this.right,
    required this.operation,
  });

  final int left;
  final int right;
  final MathOperation operation;

  int get answer => switch (operation) {
    MathOperation.add => left + right,
    MathOperation.subtract => left - right,
  };

  @override
  bool operator ==(Object other) =>
      other is MathProblem &&
      other.left == left &&
      other.right == right &&
      other.operation == operation;

  @override
  int get hashCode => Object.hash(left, right, operation);

  @override
  String toString() => 'MathProblem($left ${operation.name} $right)';
}
