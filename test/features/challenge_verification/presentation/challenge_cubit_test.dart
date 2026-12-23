import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/challenge_mode.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/challenge_verification_result.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/math_problem.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/tilt_angle_reading.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/repositories/challenge_verification_repository.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/math_problem_generator.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/resolve_offline_fallback_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_bathroom_barcode_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_prayer_rug_photo_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_standing_math_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class MockVerifyPrayerRugPhotoUseCase extends Mock
    implements VerifyPrayerRugPhotoUseCase {}

class MockVerifyBathroomBarcodeUseCase extends Mock
    implements VerifyBathroomBarcodeUseCase {}

class MockVerifyStandingMathUseCase extends Mock
    implements VerifyStandingMathUseCase {}

class MockResolveOfflineFallbackUseCase extends Mock
    implements ResolveOfflineFallbackUseCase {}

class MockChallengeVerificationRepository extends Mock
    implements ChallengeVerificationRepository {}

void main() {
  late MockVerifyPrayerRugPhotoUseCase verifyPhoto;
  late MockVerifyBathroomBarcodeUseCase verifyBarcode;
  late MockVerifyStandingMathUseCase verifyMath;
  late MockResolveOfflineFallbackUseCase resolveFallback;
  late MockChallengeVerificationRepository repository;
  const int seed = 11;

  setUpAll(() {
    registerFallbackValue(Uint8List(0));
    registerFallbackValue(
      const MathProblem(left: 10, right: 10, operation: MathOperation.add),
    );
  });

  setUp(() {
    verifyPhoto = MockVerifyPrayerRugPhotoUseCase();
    verifyBarcode = MockVerifyBathroomBarcodeUseCase();
    verifyMath = MockVerifyStandingMathUseCase();
    resolveFallback = MockResolveOfflineFallbackUseCase();
    repository = MockChallengeVerificationRepository();
    when(() => repository.watchTiltAngle()).thenAnswer(
      (_) => const Stream<Either<Failure, TiltAngleReading>>.empty(),
    );
  });

  MathProblem firstProblem() => MathProblemGenerator(Random(seed)).next();

  ChallengeCubit buildCubit() => ChallengeCubit(
    verifyPrayerRugPhoto: verifyPhoto,
    verifyBathroomBarcode: verifyBarcode,
    verifyStandingMath: verifyMath,
    resolveOfflineFallback: resolveFallback,
    mathProblemGenerator: MathProblemGenerator(Random(seed)),
    repository: repository,
  );

  group('ChallengeCubit', () {
    blocTest<ChallengeCubit, ChallengeState>(
      'emits verified when submitPhoto succeeds',
      build: buildCubit,
      setUp: () {
        when(
          () => verifyPhoto(
            imageBytes: any(named: 'imageBytes'),
            localeCode: 'en',
          ),
        ).thenAnswer(
          (_) async => const Right(
            ChallengeVerificationResult(
              isPrayerRugPresent: true,
              areFeetOnRug: true,
              isRealLivePhoto: true,
              verified: true,
              rejectionReason: '',
            ),
          ),
        );
      },
      act: (cubit) => cubit.submitPhoto(
        imageBytes: Uint8List.fromList(<int>[1, 2]),
        localeCode: 'en',
      ),
      expect: () => <ChallengeState>[
        const ChallengeState(status: ChallengeStatus.verifying),
        const ChallengeState(
          status: ChallengeStatus.verified,
          verificationResult: ChallengeVerificationResult(
            isPrayerRugPresent: true,
            areFeetOnRug: true,
            isRealLivePhoto: true,
            verified: true,
            rejectionReason: '',
          ),
        ),
      ],
    );

    for (final Failure apiOrNetworkFailure in <Failure>[
      const Failure.api(message: 'Bad key', statusCode: 400),
      const Failure.api(message: 'Unauthorized', statusCode: 401),
      const Failure.api(message: 'Rate limited', statusCode: 429),
      const Failure.api(message: 'Forbidden', statusCode: 403),
      const Failure.api(message: 'Server error', statusCode: 500),
      const Failure.network(message: 'Timeout'),
    ]) {
      blocTest<ChallengeCubit, ChallengeState>(
        'triggers offline fallback to bathroomBarcode on $apiOrNetworkFailure',
        build: buildCubit,
        setUp: () {
          when(
            () => verifyPhoto(
              imageBytes: any(named: 'imageBytes'),
              localeCode: 'en',
            ),
          ).thenAnswer((_) async => Left(apiOrNetworkFailure));
          when(
            () => resolveFallback(isCameraAvailable: true),
          ).thenAnswer((_) async => const Right(ChallengeMode.bathroomBarcode));
        },
        act: (cubit) => cubit.submitPhoto(
          imageBytes: Uint8List.fromList(<int>[1, 2]),
          localeCode: 'en',
        ),
        expect: () => <ChallengeState>[
          const ChallengeState(status: ChallengeStatus.verifying),
          ChallengeState(
            mode: ChallengeMode.bathroomBarcode,
            status: ChallengeStatus.fallbackTriggered,
            failure: apiOrNetworkFailure,
          ),
        ],
      );
    }

    blocTest<ChallengeCubit, ChallengeState>(
      'switches to standingMath when camera is unavailable',
      build: buildCubit,
      setUp: () {
        when(() => resolveFallback(isCameraAvailable: false))
            .thenAnswer((_) async => const Right(ChallengeMode.standingMath));
      },
      act: (cubit) => cubit.reportCameraUnavailable(),
      expect: () => <ChallengeState>[
        const ChallengeState(isCameraAvailable: false),
        ChallengeState(
          mode: ChallengeMode.standingMath,
          mathProblem: firstProblem(),
          status: ChallengeStatus.fallbackTriggered,
          isCameraAvailable: false,
          failure: Failure.camera(message: 'Camera unavailable'),
        ),
      ],
    );

    blocTest<ChallengeCubit, ChallengeState>(
      'user with no prayer rug can switch to standingMath after a rejection',
      build: buildCubit,
      seed: () => const ChallengeState(
        status: ChallengeStatus.rejected,
        rejectionMessage: 'No prayer rug visible',
      ),
      act: (cubit) => cubit.switchToStandingMath(),
      expect: () => <ChallengeState>[
        ChallengeState(
          mode: ChallengeMode.standingMath,
          mathProblem: firstProblem(),
        ),
      ],
    );

    blocTest<ChallengeCubit, ChallengeState>(
      'drops a photo that finishes after the user switched to math',
      build: buildCubit,
      seed: () => const ChallengeState(mode: ChallengeMode.standingMath),
      act: (cubit) => cubit.submitPhoto(
        imageBytes: Uint8List.fromList(<int>[1, 2]),
        localeCode: 'en',
      ),
      expect: () => <ChallengeState>[],
      verify: (_) => verifyNever(
        () => verifyPhoto(
          imageBytes: any(named: 'imageBytes'),
          localeCode: any(named: 'localeCode'),
        ),
      ),
    );

    blocTest<ChallengeCubit, ChallengeState>(
      'ignores the switch while a photo is being verified',
      build: buildCubit,
      seed: () => const ChallengeState(status: ChallengeStatus.verifying),
      act: (cubit) => cubit.switchToStandingMath(),
      expect: () => <ChallengeState>[],
    );

    blocTest<ChallengeCubit, ChallengeState>(
      'verifies bathroom barcode match',
      build: buildCubit,
      setUp: () {
        when(() => verifyBarcode(scannedBarcode: '123456'))
            .thenAnswer((_) async => const Right(true));
      },
      act: (cubit) => cubit.submitBarcode('123456'),
      expect: () => <ChallengeState>[
        const ChallengeState(status: ChallengeStatus.verifying),
        const ChallengeState(status: ChallengeStatus.verified),
      ],
    );

    test('opens a math alarm straight on the math challenge', () async {
      final ChallengeCubit cubit = buildCubit();

      await cubit.startWith(AlarmChallenge.math);

      expect(cubit.state.mode, ChallengeMode.standingMath);
      expect(cubit.state.mathProblem, isNotNull);
      await cubit.close();
    });

    test(
      'Fajr set to barcode with none registered stays on the photo',
      () async {
        when(
          () => resolveFallback(
            isCameraAvailable: any(named: 'isCameraAvailable'),
          ),
        ).thenAnswer((_) async => const Right(ChallengeMode.standingMath));
        final ChallengeCubit cubit = buildCubit();

        await cubit.startWith(AlarmChallenge.barcode, photoIsPrimary: true);

        expect(cubit.state.mode, ChallengeMode.photoVision);
        await cubit.close();
      },
    );

    test('keeps the camera for a photo alarm', () async {
      final ChallengeCubit cubit = buildCubit();

      await cubit.startWith(AlarmChallenge.photo);

      expect(cubit.state.mode, ChallengeMode.photoVision);
      await cubit.close();
    });

    group('standing math', () {
      late ChallengeCubit cubit;

      setUp(() {
        cubit = buildCubit()..switchToStandingMath();
      });

      tearDown(() => cubit.close());

      void stubVerdict(bool correct) {
        when(
          () => verifyMath(
            problem: any(named: 'problem'),
            answer: any(named: 'answer'),
          ),
        ).thenAnswer((_) async => Right(correct));
      }

      Future<void> answer(int value) async {
        for (final String digit in '$value'.split('')) {
          cubit.enterDigit(int.parse(digit));
        }
        await cubit.submitMathAnswer();
      }

      test('starts from problem 1 with nothing solved', () {
        expect(cubit.state.mathProblem, firstProblem());
        expect(cubit.state.mathSolvedCount, 0);
      });

      test('submits the entered number against the shown problem', () async {
        stubVerdict(true);
        final MathProblem shown = cubit.state.mathProblem!;

        await answer(85);

        verify(() => verifyMath(problem: shown, answer: 85)).called(1);
      });

      test('a correct answer counts and shows a different problem', () async {
        stubVerdict(true);
        final MathProblem first = cubit.state.mathProblem!;

        await answer(85);

        expect(cubit.state.mathSolvedCount, 1);
        expect(cubit.state.mathProblem, isNot(first));
        expect(cubit.state.mathAnswerDigits, isEmpty);
        expect(cubit.state.status, ChallengeStatus.initial);
      });

      test('three correct answers verify the challenge', () async {
        stubVerdict(true);

        await answer(1);
        await answer(2);
        await answer(3);

        expect(cubit.state.status, ChallengeStatus.verified);
        expect(cubit.state.mathSolvedCount, 3);
      });

      test('a wrong answer swaps the problem and keeps solved ones', () async {
        stubVerdict(true);
        await answer(1);
        final MathProblem second = cubit.state.mathProblem!;
        stubVerdict(false);

        await answer(2);

        expect(cubit.state.status, ChallengeStatus.rejected);
        expect(cubit.state.mathSolvedCount, 1);
        expect(cubit.state.mathProblem, isNot(second));
        expect(cubit.state.mathAnswerDigits, isEmpty);
      });

      test('wrong answers never lock the user out', () async {
        stubVerdict(false);
        for (int i = 0; i < 12; i++) {
          await answer(9);
        }

        stubVerdict(true);
        await answer(1);
        await answer(2);
        await answer(3);

        expect(cubit.state.status, ChallengeStatus.verified);
      });

      test(
        'a wrong angle keeps problem, digits and counts untouched',
        () async {
          stubVerdict(true);
          await answer(1);
          final MathProblem second = cubit.state.mathProblem!;
          when(
            () => verifyMath(
              problem: any(named: 'problem'),
              answer: any(named: 'answer'),
            ),
          ).thenAnswer(
            (_) async =>
                const Left(Failure.sensor(message: 'tilt out of range')),
          );
          cubit
            ..enterDigit(4)
            ..enterDigit(2);

          await cubit.submitMathAnswer();

          expect(cubit.state.status, ChallengeStatus.rejected);
          expect(cubit.state.failure, isA<SensorFailure>());
          expect(cubit.state.mathProblem, second);
          expect(cubit.state.mathAnswerDigits, '42');
          expect(cubit.state.mathSolvedCount, 1);
        },
      );

      test('keeps at most three digits and deletes the last one', () {
        cubit
          ..enterDigit(1)
          ..enterDigit(2)
          ..enterDigit(3)
          ..enterDigit(4);
        expect(cubit.state.mathAnswerDigits, '123');

        cubit.deleteDigit();
        expect(cubit.state.mathAnswerDigits, '12');
      });

      test('confirming with no digits does not ask for a verdict', () async {
        await cubit.submitMathAnswer();

        verifyNever(
          () => verifyMath(
            problem: any(named: 'problem'),
            answer: any(named: 'answer'),
          ),
        );
      });

      test('typing a digit after a rejection clears the rejection', () async {
        stubVerdict(false);
        await answer(9);

        cubit.enterDigit(1);

        expect(cubit.state.status, ChallengeStatus.initial);
      });
    });

    test('does not throw when closed while submitPhoto is in flight', () async {
      final completer =
          Completer<Either<Failure, ChallengeVerificationResult>>();
      when(
        () => verifyPhoto(
          imageBytes: any(named: 'imageBytes'),
          localeCode: any(named: 'localeCode'),
        ),
      ).thenAnswer((_) => completer.future);

      final cubit = buildCubit();
      final future = cubit.submitPhoto(
        imageBytes: Uint8List.fromList(<int>[1, 2]),
        localeCode: 'en',
      );
      await cubit.close();
      completer.complete(
        const Right(
          ChallengeVerificationResult(
            isPrayerRugPresent: true,
            areFeetOnRug: true,
            isRealLivePhoto: true,
            verified: true,
            rejectionReason: '',
          ),
        ),
      );
      await future;
    });
  });
}
