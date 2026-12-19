import 'dart:math';
import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/core/l10n/app_localization_delegates.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/challenge_mode.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/challenge_verification_result.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/tilt_angle_reading.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/repositories/challenge_verification_repository.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/math_problem_generator.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/resolve_offline_fallback_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_bathroom_barcode_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_prayer_rug_photo_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_standing_math_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_state.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/pages/challenge_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class MockChallengeVerificationRepository extends Mock
    implements ChallengeVerificationRepository {}

Future<CameraController?> failingCameraInit() async =>
    throw StateError('no camera');

void main() {
  late MockChallengeVerificationRepository repository;
  late ChallengeCubit cubit;

  setUpAll(() {
    registerFallbackValue(Uint8List(0));
  });

  setUp(() {
    repository = MockChallengeVerificationRepository();
    when(() => repository.watchTiltAngle()).thenAnswer(
      (_) => Stream<Either<Failure, TiltAngleReading>>.value(
        Right(TiltAngleReading.fromPitch(0)),
      ),
    );
    when(() => repository.getCurrentTiltAngle())
        .thenAnswer((_) async => Right(TiltAngleReading.fromPitch(0)));
    when(() => repository.hasRegisteredBathroomBarcode())
        .thenAnswer((_) async => const Right(false));
    when(
      () => repository.verifyPrayerRugPhoto(
        imageBytes: any(named: 'imageBytes'),
        localeCode: any(named: 'localeCode'),
      ),
    ).thenAnswer(
      (_) => Completer<Either<Failure, ChallengeVerificationResult>>().future,
    );
    cubit = ChallengeCubit(
      verifyPrayerRugPhoto: VerifyPrayerRugPhotoUseCase(repository),
      verifyBathroomBarcode: VerifyBathroomBarcodeUseCase(repository),
      verifyStandingMath: VerifyStandingMathUseCase(repository),
      resolveOfflineFallback: ResolveOfflineFallbackUseCase(repository),
      mathProblemGenerator: MathProblemGenerator(Random(1)),
      repository: repository,
    );
  });

  tearDown(() => cubit.close());

  Widget page({
    Future<CameraController?> Function()? cameraInitializer,
    Future<Uint8List> Function()? capture,
  }) {
    return MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: BlocProvider<ChallengeCubit>.value(
        value: cubit,
        child: ChallengePage(
          cameraInitializerOverride: cameraInitializer,
          scannerOverride: const SizedBox(),
          onCapturePhotoOverride: capture,
        ),
      ),
    );
  }

  testWidgets('falls back after the camera takes longer than 10s to start', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      page(cameraInitializer: () => Completer<CameraController?>().future),
    );
    await tester.pump(const Duration(seconds: 9));
    expect(cubit.state.isCameraAvailable, isTrue);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(cubit.state.isCameraAvailable, isFalse);
    expect(cubit.state.mode, ChallengeMode.standingMath);
    expect(
      find.text('Camera unavailable. Switching to Standing Math Challenge.'),
      findsOneWidget,
    );
  });

  testWidgets('falls back when camera start-up throws a non-camera error', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(page(cameraInitializer: failingCameraInit));
    await tester.pump();
    await tester.pump();

    expect(cubit.state.isCameraAvailable, isFalse);
    expect(cubit.state.mode, ChallengeMode.standingMath);
  });

  testWidgets('falls back when taking the picture takes longer than 8s', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      page(
        cameraInitializer: () => Completer<CameraController?>().future,
        capture: () => Completer<Uint8List>().future,
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(FilledButton).first);
    await tester.pump(const Duration(seconds: 7));
    expect(cubit.state.isCameraAvailable, isTrue);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(cubit.state.isCameraAvailable, isFalse);
    expect(cubit.state.mode, ChallengeMode.standingMath);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('falls back when taking the picture throws', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      page(
        cameraInitializer: () => Completer<CameraController?>().future,
        capture: () async => throw StateError('capture failed'),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(FilledButton).first);
    await tester.pump();
    await tester.pump();

    expect(cubit.state.mode, ChallengeMode.standingMath);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('switch button turns on 8s after verification starts', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      page(
        cameraInitializer: () => Completer<CameraController?>().future,
        capture: () async => Uint8List.fromList(<int>[1, 2, 3]),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(FilledButton).first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 7));
    final Finder switchButton = find.byKey(
      const Key('challenge_switch_to_math_button'),
    );
    expect(cubit.state.status, ChallengeStatus.verifying);
    expect(tester.widget<TextButton>(switchButton).onPressed, isNull);

    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<TextButton>(switchButton).onPressed, isNotNull);

    await tester.tap(switchButton);
    await tester.pump();

    expect(cubit.state.mode, ChallengeMode.standingMath);
    await tester.pump(const Duration(seconds: 25));
  });
}
