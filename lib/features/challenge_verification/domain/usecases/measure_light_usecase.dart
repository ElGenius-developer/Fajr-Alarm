import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/light_measurement.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/light_thresholds.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/luma_grid.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/repositories/light_check_repository.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/light_evaluator.dart';
import 'package:fpdart/fpdart.dart';

class MeasureLightUseCase {
  const MeasureLightUseCase(this._repository, this._evaluator);

  final LightCheckRepository _repository;
  final LightEvaluator _evaluator;

  LightThresholds get thresholds => _evaluator.thresholds;

  /// Emits one measurement once enough frames arrived; cancel afterwards to
  /// release the camera.
  Stream<Either<Failure, LightMeasurement>> call() {
    final List<LumaGrid> frames = <LumaGrid>[];
    // Not `async*`: cancelling one that waits for a frame would not reach the
    // camera until a frame arrives.
    return _repository.watchLuma().expand(
      (Either<Failure, LumaGrid> result) => result.fold(
        (Failure failure) => <Either<Failure, LightMeasurement>>[Left(failure)],
        (LumaGrid frame) {
          frames.add(frame);
          if (frames.length != thresholds.framesPerCheck) {
            return const <Either<Failure, LightMeasurement>>[];
          }
          return <Either<Failure, LightMeasurement>>[
            Right(_evaluator.evaluate(frames)),
          ];
        },
      ),
    );
  }
}
