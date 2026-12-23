import 'dart:async';

import 'package:camera/camera.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/light_measurement.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/light_thresholds.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/verification_timeouts.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/measure_light_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/light_check_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';

class LightCheckCubit extends Cubit<LightCheckState> {
  LightCheckCubit({
    required this._measureLight,
    this.preview,
    this._timeouts = const VerificationTimeouts(),
  }) : super(const LightCheckState.initial());

  final MeasureLightUseCase _measureLight;
  final VerificationTimeouts _timeouts;

  /// The running camera, for drawing a preview. Null in tests.
  final ValueListenable<CameraController?>? preview;

  StreamSubscription<Either<Failure, LightMeasurement>>? _subscription;
  Future<void>? _release;
  Timer? _deadline;
  int _failedCount = 0;
  bool _isRinging = false;

  LightThresholds get thresholds => _measureLight.thresholds;

  /// Starts an attempt, or a retry. The whole attempt is bounded by
  /// [VerificationTimeouts.cameraInit], so it can never spin forever.
  Future<void> start() async {
    if (isClosed || state is LightCheckMeasuring || state is LightCheckPassed) {
      return;
    }
    if (_isRinging && state is! LightCheckInitial) return;
    emit(LightCheckState.measuring(failedCount: _failedCount));
    _deadline = Timer(
      _timeouts.cameraInit,
      () => _giveUp(const Failure.camera(message: 'No camera frames in time.')),
    );
    await _release;
    if (isClosed || state is! LightCheckMeasuring) return;
    _subscription = _measureLight().listen(
      (Either<Failure, LightMeasurement> result) =>
          result.fold(_giveUp, _judge),
      onDone: () =>
          _giveUp(const Failure.camera(message: 'The camera stopped.')),
    );
  }

  /// The alarm started ringing: the attempt under way may still pass, but no
  /// other follows it.
  void alarmStartedRinging() {
    if (isClosed || _isRinging) return;
    _isRinging = true;
    switch (state) {
      case final LightCheckFailed failed:
        emit(failed.copyWith(isRinging: true));
      case final LightCheckUnavailable unavailable:
        emit(unavailable.copyWith(isRinging: true));
      case LightCheckInitial() || LightCheckMeasuring() || LightCheckPassed():
        break;
    }
  }

  void _judge(LightMeasurement measurement) {
    _stopCamera();
    if (measurement.passed) {
      emit(LightCheckState.passed(measurement));
      return;
    }
    _failedCount++;
    emit(
      LightCheckState.failed(
        count: _failedCount,
        measurement: measurement,
        isRinging: _isRinging,
      ),
    );
  }

  void _giveUp(Failure failure) {
    if (isClosed || state is! LightCheckMeasuring) return;
    _stopCamera();
    emit(
      LightCheckState.unavailable(
        failure: failure,
        failedCount: _failedCount,
        isRinging: _isRinging,
      ),
    );
  }

  void _stopCamera() {
    _deadline?.cancel();
    final Future<void>? release = _subscription?.cancel();
    _subscription = null;
    if (release != null) _release = release;
  }

  @override
  Future<void> close() async {
    _stopCamera();
    final Future<void>? release = _release;
    await super.close();
    await release;
  }
}
