import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/challenge_mode.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/challenge_verification_result.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/tilt_angle_reading.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/verification_timeouts.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/repositories/challenge_verification_repository.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/math_problem_generator.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/resolve_offline_fallback_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_bathroom_barcode_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_prayer_rug_photo_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_standing_math_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

const ChallengeVerificationResult _accepted = ChallengeVerificationResult(
  isPrayerRugPresent: true,
  areFeetOnRug: true,
  isRealLivePhoto: true,
  verified: true,
  rejectionReason: '',
);

class _FakeRepository implements ChallengeVerificationRepository {
  final List<Completer<Either<Failure, ChallengeVerificationResult>>> calls =
      <Completer<Either<Failure, ChallengeVerificationResult>>>[];
  int cancelCount = 0;
  bool hasBarcode = false;

  @override
  Future<Either<Failure, ChallengeVerificationResult>> verifyPrayerRugPhoto({
    required Uint8List imageBytes,
    required String localeCode,
  }) {
    final Completer<Either<Failure, ChallengeVerificationResult>> call =
        Completer<Either<Failure, ChallengeVerificationResult>>();
    calls.add(call);
    return call.future;
  }

  @override
  void cancelPhotoVerification() => cancelCount++;

  @override
  Future<Either<Failure, TiltAngleReading>> getCurrentTiltAngle() async =>
      Right(TiltAngleReading.fromPitch(0));

  @override
  Future<Either<Failure, bool>> hasRegisteredBathroomBarcode() async =>
      Right(hasBarcode);

  @override
  Stream<Either<Failure, TiltAngleReading>> watchTiltAngle() =>
      const Stream<Either<Failure, TiltAngleReading>>.empty();

  @override
  Future<Either<Failure, bool>> verifyBathroomBarcode({
    required String scannedBarcode,
  }) async => const Right(false);
}

void main() {
  late _FakeRepository repository;
  late ChallengeCubit cubit;
  late Uint8List photo;

  setUp(() {
    repository = _FakeRepository();
    photo = Uint8List.fromList(<int>[1, 2, 3]);
    cubit = ChallengeCubit(
      verifyPrayerRugPhoto: VerifyPrayerRugPhotoUseCase(repository),
      verifyBathroomBarcode: VerifyBathroomBarcodeUseCase(repository),
      verifyStandingMath: VerifyStandingMathUseCase(repository),
      resolveOfflineFallback: ResolveOfflineFallbackUseCase(repository),
      mathProblemGenerator: MathProblemGenerator(Random(1)),
      repository: repository,
    );
  });

  Future<void> submit() =>
      cubit.submitPhoto(imageBytes: photo, localeCode: 'en');

  void elapse(FakeAsync async, Duration duration) {
    async.elapse(duration);
    async.flushMicrotasks();
  }

  test('falls back to math after 20s when Gemini never answers', () {
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 19));
      expect(cubit.state.status, ChallengeStatus.verifying);

      elapse(async, const Duration(seconds: 1));

      expect(cubit.state.status, ChallengeStatus.fallbackTriggered);
      expect(cubit.state.mode, ChallengeMode.standingMath);
      expect(cubit.state.failure, isA<NetworkFailure>());
    });
  });

  test('falls back to the barcode challenge on timeout when one exists', () {
    repository.hasBarcode = true;
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 20));

      expect(cubit.state.mode, ChallengeMode.bathroomBarcode);
    });
  });

  test('cancels the in-flight request when the 20s budget expires', () {
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 20));

      expect(repository.cancelCount, 1);
    });
  });

  test('clears the photo bytes when the budget expires', () {
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 20));

      expect(photo.every((int b) => b == 0), isTrue);
    });
  });

  test('ignores a Gemini answer that arrives after the timeout', () {
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 20));

      repository.calls.single.complete(const Right(_accepted));
      elapse(async, Duration.zero);

      expect(cubit.state.status, ChallengeStatus.fallbackTriggered);
      expect(cubit.state.verificationResult, isNull);
    });
  });

  test('keeps the manual switch disabled before 8s of verifying', () {
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 7));

      expect(cubit.state.canSwitchWhileVerifying, isFalse);
      cubit.switchToStandingMath();
      expect(cubit.state.mode, ChallengeMode.photoVision);
      expect(cubit.state.status, ChallengeStatus.verifying);
    });
  });

  test('enables the manual switch 8s after verification starts', () {
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 8));

      expect(cubit.state.canSwitchWhileVerifying, isTrue);
    });
  });

  test('switching while verifying cancels the request and clears bytes', () {
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 8));

      cubit.switchToStandingMath();
      elapse(async, Duration.zero);

      expect(cubit.state.mode, ChallengeMode.standingMath);
      expect(cubit.state.status, ChallengeStatus.initial);
      expect(cubit.state.canSwitchWhileVerifying, isFalse);
      expect(repository.cancelCount, 1);
      expect(photo.every((int b) => b == 0), isTrue);
    });
  });

  test('ignores a Gemini answer that arrives after the manual switch', () {
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 8));
      cubit.switchToStandingMath();

      repository.calls.single.complete(const Right(_accepted));
      elapse(async, Duration.zero);

      expect(cubit.state.mode, ChallengeMode.standingMath);
      expect(cubit.state.status, ChallengeStatus.initial);
    });
  });

  test('closing the cubit cancels the request and the timers', () {
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 2));

      unawaited(cubit.close());
      elapse(async, Duration.zero);

      expect(repository.cancelCount, 1);
      expect(photo.every((int b) => b == 0), isTrue);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('a quick accepted photo does not wait for any timer', () {
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 1));
      repository.calls.single.complete(const Right(_accepted));
      elapse(async, Duration.zero);

      expect(cubit.state.status, ChallengeStatus.verified);
      expect(repository.cancelCount, 0);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('a quick rejected photo stays on the photo challenge', () {
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, Duration.zero);
      repository.calls.single.complete(
        const Right(
          ChallengeVerificationResult(
            isPrayerRugPresent: false,
            areFeetOnRug: false,
            isRealLivePhoto: true,
            verified: false,
            rejectionReason: 'No rug',
          ),
        ),
      );
      elapse(async, Duration.zero);

      expect(cubit.state.status, ChallengeStatus.rejected);
      expect(cubit.state.mode, ChallengeMode.photoVision);
      expect(cubit.state.canSwitchWhileVerifying, isFalse);
    });
  });

  test('clears a photo captured after the user left the photo challenge', () {
    fakeAsync((FakeAsync async) {
      cubit.switchToStandingMath();

      unawaited(submit());
      async.flushMicrotasks();

      expect(photo.every((int b) => b == 0), isTrue);
      expect(repository.calls, isEmpty);
    });
  });

  test('uses injected timeouts', () {
    cubit = ChallengeCubit(
      verifyPrayerRugPhoto: VerifyPrayerRugPhotoUseCase(repository),
      verifyBathroomBarcode: VerifyBathroomBarcodeUseCase(repository),
      verifyStandingMath: VerifyStandingMathUseCase(repository),
      resolveOfflineFallback: ResolveOfflineFallbackUseCase(repository),
      mathProblemGenerator: MathProblemGenerator(Random(1)),
      repository: repository,
      timeouts: const VerificationTimeouts(
        photoVerification: Duration(seconds: 3),
      ),
    );
    fakeAsync((FakeAsync async) {
      unawaited(submit());
      elapse(async, const Duration(seconds: 3));

      expect(cubit.state.status, ChallengeStatus.fallbackTriggered);
    });
  });
}
