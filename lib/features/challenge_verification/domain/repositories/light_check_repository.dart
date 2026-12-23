import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/luma_grid.dart';
import 'package:fpdart/fpdart.dart';

abstract interface class LightCheckRepository {
  /// Exposure-stable frames from the camera. The camera stays on only while the
  /// stream is listened to.
  Stream<Either<Failure, LumaGrid>> watchLuma();
}
