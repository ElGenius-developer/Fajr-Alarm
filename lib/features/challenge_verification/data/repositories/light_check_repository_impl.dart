import 'dart:async';

import 'package:camera/camera.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/data/datasources/light_frame_data_source.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/luma_grid.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/repositories/light_check_repository.dart';
import 'package:fpdart/fpdart.dart';

class LightCheckRepositoryImpl implements LightCheckRepository {
  const LightCheckRepositoryImpl(this._dataSource);

  static const Set<String> _permissionCodes = <String>{
    'CameraAccessDenied',
    'CameraAccessDeniedWithoutPrompt',
    'CameraAccessRestricted',
  };

  final LightFrameDataSource _dataSource;

  @override
  Stream<Either<Failure, LumaGrid>> watchLuma() =>
      _dataSource.frames().transform(
        StreamTransformer<LumaGrid, Either<Failure, LumaGrid>>.fromHandlers(
          handleData: (LumaGrid grid, sink) => sink.add(Right(grid)),
          handleError: (Object error, StackTrace stackTrace, sink) =>
              sink.add(Left(_toFailure(error))),
        ),
      );

  Failure _toFailure(Object error) =>
      error is CameraException && _permissionCodes.contains(error.code)
      ? Failure.permission(message: error.toString())
      : Failure.camera(message: error.toString());
}
