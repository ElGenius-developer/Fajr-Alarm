import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/math_problem.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/tilt_angle_reading.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/repositories/challenge_verification_repository.dart';
import 'package:fpdart/fpdart.dart';

/// Checks one Standing Math Challenge answer. An answer given while the phone
/// is outside -60° to 25° is rejected with a sensor failure instead of being
/// judged, so the caller never counts it as a mistake.
class VerifyStandingMathUseCase {
  const VerifyStandingMathUseCase(this._repository);

  final ChallengeVerificationRepository _repository;

  Future<Either<Failure, bool>> call({
    required MathProblem problem,
    required int answer,
  }) async {
    final Either<Failure, TiltAngleReading> tiltResult = await _repository
        .getCurrentTiltAngle();

    return tiltResult.flatMap((TiltAngleReading reading) {
      if (!reading.isWithinMathRange) {
        return Left(
          Failure.sensor(
            message:
                'Math tilt out of range (${reading.pitchDegrees.toStringAsFixed(1)}°).',
          ),
        );
      }
      return Right(answer == problem.answer);
    });
  }
}
