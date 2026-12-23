import 'dart:async';
import 'dart:typed_data';

import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/challenge_mode.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/challenge_verification_result.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/math_problem.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/tilt_angle_reading.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/verification_timeouts.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/repositories/challenge_verification_repository.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/math_problem_generator.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/resolve_offline_fallback_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_bathroom_barcode_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_prayer_rug_photo_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_standing_math_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';

/// Coordinates Proof-of-Action challenge verification, tilt monitoring,
/// and automatic offline fallback transitions.
class ChallengeCubit extends Cubit<ChallengeState> {
  ChallengeCubit({
    required this._verifyPrayerRugPhoto,
    required this._verifyBathroomBarcode,
    required this._verifyStandingMath,
    required this._resolveOfflineFallback,
    required this._mathProblemGenerator,
    required this._repository,
    this._timeouts = const VerificationTimeouts(),
  }) : super(const ChallengeState());

  final VerifyPrayerRugPhotoUseCase _verifyPrayerRugPhoto;
  final VerifyBathroomBarcodeUseCase _verifyBathroomBarcode;
  final VerifyStandingMathUseCase _verifyStandingMath;
  final ResolveOfflineFallbackUseCase _resolveOfflineFallback;
  final MathProblemGenerator _mathProblemGenerator;
  final ChallengeVerificationRepository _repository;
  final VerificationTimeouts _timeouts;

  static const int requiredMathProblems = 3;
  static const int _maxAnswerDigits = 3;

  StreamSubscription<Either<Failure, TiltAngleReading>>? _tiltSubscription;
  Timer? _deadlineTimer;
  Timer? _switchEnableTimer;
  Completer<Either<Failure, ChallengeVerificationResult>>? _photoOutcome;
  int _photoAttempt = 0;

  /// Begins listening to live accelerometer tilt readings.
  void startTiltMonitoring() {
    _tiltSubscription?.cancel();
    _tiltSubscription = _repository.watchTiltAngle().listen((
      Either<Failure, TiltAngleReading> result,
    ) {
      if (isClosed) return;
      result.fold(
        (Failure failure) => _safeEmit(state.copyWith(failure: failure)),
        (TiltAngleReading reading) =>
            _safeEmit(state.copyWith(tiltReading: reading)),
      );
    });
  }

  /// Toggles the camera torch state.
  void toggleTorch() {
    _safeEmit(state.copyWith(isTorchOn: !state.isTorchOn));
  }

  /// Appends [digit] (0-9) to the answer being entered.
  void enterDigit(int digit) {
    if (state.mode != ChallengeMode.standingMath ||
        state.status == ChallengeStatus.verifying ||
        state.status == ChallengeStatus.verified ||
        state.mathAnswerDigits.length >= _maxAnswerDigits) {
      return;
    }
    _safeEmit(
      state.copyWith(
        mathAnswerDigits: '${state.mathAnswerDigits}$digit',
        status: _clearRejection(state.status),
        rejectionMessage: null,
        failure: null,
      ),
    );
  }

  /// Removes the last entered digit.
  void deleteDigit() {
    if (state.mathAnswerDigits.isEmpty ||
        state.status == ChallengeStatus.verifying ||
        state.status == ChallengeStatus.verified) {
      return;
    }
    _safeEmit(
      state.copyWith(
        mathAnswerDigits: state.mathAnswerDigits.substring(
          0,
          state.mathAnswerDigits.length - 1,
        ),
        status: _clearRejection(state.status),
        rejectionMessage: null,
        failure: null,
      ),
    );
  }

  /// Submits a live camera photo for Gemini Vision verification.
  ///
  /// The whole verification is bounded by [VerificationTimeouts.photoVerification];
  /// on expiry the request is cancelled and the offline fallback starts.
  Future<void> submitPhoto({
    required Uint8List imageBytes,
    required String localeCode,
  }) async {
    if (isClosed || state.mode != ChallengeMode.photoVision) {
      _wipe(imageBytes);
      return;
    }
    final int attempt = ++_photoAttempt;
    final Completer<Either<Failure, ChallengeVerificationResult>> outcome =
        Completer<Either<Failure, ChallengeVerificationResult>>();
    _photoOutcome = outcome;
    emit(
      state.copyWith(
        status: ChallengeStatus.verifying,
        rejectionMessage: null,
        failure: null,
      ),
    );

    _switchEnableTimer = Timer(_timeouts.switchEnabledAfter, () {
      if (attempt == _photoAttempt) {
        _safeEmit(state.copyWith(canSwitchWhileVerifying: true));
      }
    });
    _deadlineTimer = Timer(_timeouts.photoVerification, () {
      _repository.cancelPhotoVerification();
      _complete(
        outcome,
        const Left(Failure.network(message: 'Photo verification timed out.')),
      );
    });
    unawaited(
      _verifyPrayerRugPhoto(
        imageBytes: imageBytes,
        localeCode: localeCode,
      ).then(
        (Either<Failure, ChallengeVerificationResult> value) =>
            _complete(outcome, value),
        onError: (Object error) => _complete(
          outcome,
          Left(Failure.unexpected(message: error.toString())),
        ),
      ),
    );

    final Either<Failure, ChallengeVerificationResult> result;
    try {
      result = await outcome.future;
    } finally {
      _wipe(imageBytes);
    }
    if (attempt != _photoAttempt) return;
    _cancelPhotoTimers();
    if (isClosed) return;

    await result.fold(
      (Failure failure) async {
        if (_shouldTriggerOfflineFallback(failure)) {
          await _switchToOfflineFallback(failure: failure);
        } else {
          _safeEmit(
            state.copyWith(
              status: ChallengeStatus.rejected,
              failure: failure,
              rejectionMessage: failure.message,
            ),
          );
        }
      },
      (ChallengeVerificationResult verification) async {
        if (verification.verified) {
          _safeEmit(
            state.copyWith(
              status: ChallengeStatus.verified,
              verificationResult: verification,
              rejectionMessage: null,
            ),
          );
        } else {
          _safeEmit(
            state.copyWith(
              status: ChallengeStatus.rejected,
              verificationResult: verification,
              rejectionMessage: verification.rejectionReason,
            ),
          );
        }
      },
    );
  }

  /// Submits a scanned barcode for Bathroom Barcode Challenge.
  Future<void> submitBarcode(String scannedBarcode) async {
    if (isClosed ||
        state.status == ChallengeStatus.verifying ||
        state.status == ChallengeStatus.verified) {
      return;
    }

    emit(
      state.copyWith(
        status: ChallengeStatus.verifying,
        rejectionMessage: null,
        failure: null,
      ),
    );

    final Either<Failure, bool> result = await _verifyBathroomBarcode(
      scannedBarcode: scannedBarcode,
    );
    if (isClosed) return;

    result.fold(
      (Failure failure) => _safeEmit(
        state.copyWith(
          status: ChallengeStatus.rejected,
          failure: failure,
          rejectionMessage: failure.message,
        ),
      ),
      (bool matched) => _safeEmit(
        state.copyWith(
          status: matched ? ChallengeStatus.verified : ChallengeStatus.rejected,
        ),
      ),
    );
  }

  /// Checks the entered answer for the current Standing Math problem.
  ///
  /// A correct answer counts and moves on; a wrong one swaps the problem. An
  /// answer given at a wrong phone angle is rejected without either effect.
  Future<void> submitMathAnswer() async {
    final MathProblem? problem = state.mathProblem;
    if (isClosed ||
        problem == null ||
        state.mathAnswerDigits.isEmpty ||
        state.status == ChallengeStatus.verifying ||
        state.status == ChallengeStatus.verified) {
      return;
    }
    emit(
      state.copyWith(
        status: ChallengeStatus.verifying,
        rejectionMessage: null,
        failure: null,
      ),
    );

    final Either<Failure, bool> result = await _verifyStandingMath(
      problem: problem,
      answer: int.parse(state.mathAnswerDigits),
    );
    if (isClosed) return;

    result.fold(
      (Failure failure) => _safeEmit(
        state.copyWith(
          status: ChallengeStatus.rejected,
          failure: failure,
          rejectionMessage: failure.message,
        ),
      ),
      (bool correct) => _safeEmit(
        correct ? _afterCorrectAnswer(problem) : _afterWrongAnswer(problem),
      ),
    );
  }

  ChallengeState _afterCorrectAnswer(MathProblem solved) {
    final int solvedCount = state.mathSolvedCount + 1;
    if (solvedCount >= requiredMathProblems) {
      return state.copyWith(
        status: ChallengeStatus.verified,
        mathSolvedCount: solvedCount,
        mathAnswerDigits: '',
      );
    }
    return state.copyWith(
      status: ChallengeStatus.initial,
      mathSolvedCount: solvedCount,
      mathProblem: _mathProblemGenerator.next(previous: solved),
      mathAnswerDigits: '',
    );
  }

  ChallengeState _afterWrongAnswer(MathProblem wrong) {
    return state.copyWith(
      status: ChallengeStatus.rejected,
      mathProblem: _mathProblemGenerator.next(previous: wrong),
      mathAnswerDigits: '',
    );
  }

  ChallengeStatus _clearRejection(ChallengeStatus status) =>
      status == ChallengeStatus.rejected ? ChallengeStatus.initial : status;

  /// Lets a user who is awake but has no prayer rug (or no registered barcode
  /// product nearby) finish with the Standing Math Challenge instead of
  /// staying stuck.
  void switchToStandingMath() {
    final bool blockedWhileVerifying =
        state.status == ChallengeStatus.verifying &&
        !state.canSwitchWhileVerifying;
    if (blockedWhileVerifying || state.status == ChallengeStatus.verified) {
      return;
    }
    _abandonPhotoVerification();
    _safeEmit(
      _enterMath(state).copyWith(
        status: ChallengeStatus.initial,
        rejectionMessage: null,
        failure: null,
      ),
    );
  }

  /// Opens the challenge the alarm is configured with. A barcode that was never
  /// registered falls back to math, except that with [photoIsPrimary] (Fajr,
  /// whose math is only a backup) it stays on the photo.
  Future<void> startWith(
    AlarmChallenge challenge, {
    bool photoIsPrimary = false,
  }) async {
    switch (challenge) {
      case AlarmChallenge.photo:
        return;
      case AlarmChallenge.math:
        switchToStandingMath();
      case AlarmChallenge.barcode:
        final Either<Failure, ChallengeMode> resolved =
            await _resolveOfflineFallback(
              isCameraAvailable: state.isCameraAvailable,
            );
        final ChallengeMode mode = resolved.getOrElse(
          (_) => ChallengeMode.standingMath,
        );
        if (mode == ChallengeMode.standingMath) {
          if (!photoIsPrimary) switchToStandingMath();
        } else {
          _safeEmit(state.copyWith(mode: mode));
        }
    }
  }

  /// Marks the camera as unavailable and switches directly to the offline fallback.
  Future<void> reportCameraUnavailable() async {
    if (isClosed) return;
    _abandonPhotoVerification();
    emit(state.copyWith(isCameraAvailable: false));
    await _switchToOfflineFallback(
      failure: const Failure.camera(message: 'Camera unavailable'),
    );
  }

  Future<void> _switchToOfflineFallback({Failure? failure}) async {
    if (isClosed) return;
    final Either<Failure, ChallengeMode> fallback =
        await _resolveOfflineFallback(
          isCameraAvailable: state.isCameraAvailable,
        );
    if (isClosed) return;

    final ChallengeMode mode = fallback.getOrElse(
      (_) => ChallengeMode.standingMath,
    );
    final ChallengeState next = mode == ChallengeMode.standingMath
        ? _enterMath(state)
        : state;
    _safeEmit(
      next.copyWith(
        mode: mode,
        status: ChallengeStatus.fallbackTriggered,
        failure: failure,
      ),
    );
  }

  /// Starts the math challenge from problem 1.
  ChallengeState _enterMath(ChallengeState from) => from.copyWith(
    mode: ChallengeMode.standingMath,
    mathProblem: _mathProblemGenerator.next(),
    mathSolvedCount: 0,
    mathAnswerDigits: '',
  );

  void _safeEmit(ChallengeState nextState) {
    if (isClosed) return;
    final bool leavesVerifying =
        nextState.status != ChallengeStatus.verifying &&
        nextState.canSwitchWhileVerifying;
    emit(
      leavesVerifying
          ? nextState.copyWith(canSwitchWhileVerifying: false)
          : nextState,
    );
  }

  void _complete(
    Completer<Either<Failure, ChallengeVerificationResult>> outcome,
    Either<Failure, ChallengeVerificationResult> value,
  ) {
    if (!outcome.isCompleted) outcome.complete(value);
  }

  void _cancelPhotoTimers() {
    _deadlineTimer?.cancel();
    _switchEnableTimer?.cancel();
    _deadlineTimer = null;
    _switchEnableTimer = null;
  }

  /// Drops any in-flight photo verification so a late Gemini answer is ignored.
  void _abandonPhotoVerification() {
    _photoAttempt++;
    _cancelPhotoTimers();
    final Completer<Either<Failure, ChallengeVerificationResult>>? pending =
        _photoOutcome;
    _photoOutcome = null;
    if (pending != null && !pending.isCompleted) {
      _repository.cancelPhotoVerification();
      pending.complete(
        const Left(Failure.network(message: 'Photo verification cancelled.')),
      );
    }
  }

  void _wipe(Uint8List bytes) {
    if (bytes.isNotEmpty) bytes.fillRange(0, bytes.length, 0);
  }

  bool _shouldTriggerOfflineFallback(Failure failure) {
    return switch (failure) {
      NetworkFailure() => true,
      QuotaExceededFailure() => true,
      ApiFailure(:final int? statusCode) =>
        statusCode == 400 ||
            statusCode == 401 ||
            statusCode == 403 ||
            statusCode == 429 ||
            (statusCode != null && statusCode >= 500),
      _ => false,
    };
  }

  @override
  Future<void> close() async {
    _abandonPhotoVerification();
    await _tiltSubscription?.cancel();
    return super.close();
  }
}
