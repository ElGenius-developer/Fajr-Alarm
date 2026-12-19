import 'dart:math';
import 'dart:async';
import 'dart:typed_data';

import 'package:fajr_alarm/core/l10n/app_localization_delegates.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/l10n/localized_digits.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/challenge_mode.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/math_problem.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/tilt_angle_reading.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/repositories/challenge_verification_repository.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/math_problem_generator.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/resolve_offline_fallback_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_bathroom_barcode_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_prayer_rug_photo_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/verify_standing_math_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/pages/challenge_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class MockChallengeVerificationRepository extends Mock
    implements ChallengeVerificationRepository {}

void main() {
  late MockChallengeVerificationRepository repository;
  late StreamController<Either<Failure, TiltAngleReading>> tiltController;
  late ChallengeCubit cubit;

  setUp(() {
    repository = MockChallengeVerificationRepository();
    tiltController =
        StreamController<Either<Failure, TiltAngleReading>>.broadcast();
    when(() => repository.watchTiltAngle())
        .thenAnswer((_) => tiltController.stream);

    cubit = ChallengeCubit(
      verifyPrayerRugPhoto: VerifyPrayerRugPhotoUseCase(repository),
      verifyBathroomBarcode: VerifyBathroomBarcodeUseCase(repository),
      verifyStandingMath: VerifyStandingMathUseCase(repository),
      resolveOfflineFallback: ResolveOfflineFallbackUseCase(repository),
      mathProblemGenerator: MathProblemGenerator(Random(1)),
      repository: repository,
    );
  });

  tearDown(() async {
    await cubit.close();
    await tiltController.close();
  });

  Widget buildTestablePage({Locale? locale, VoidCallback? onCompleted}) {
    return MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale ?? const Locale('en'),
      home: BlocProvider<ChallengeCubit>.value(
        value: cubit,
        child: ChallengePage(
          onChallengeCompleted: onCompleted,
          cameraPreviewOverride: const SizedBox(key: Key('mock-camera')),
          scannerOverride: const SizedBox(key: Key('mock-scanner')),
          onCapturePhotoOverride: () async =>
              Uint8List.fromList(<int>[1, 2, 3]),
        ),
      ),
    );
  }

  testWidgets(
    'capture button is disabled when tilt is invalid and enabled when valid',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildTestablePage());
      await tester.pumpAndSettle();

      // Initially no tilt reading -> disabled
      FilledButton captureButton = tester.widget<FilledButton>(
        find.byType(FilledButton),
      );
      expect(captureButton.onPressed, isNull);

      // Emit valid standing tilt (5°)
      tiltController.add(Right(TiltAngleReading.fromPitch(5.0)));
      await tester.pump(Duration.zero);
      await tester.pump();

      captureButton = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(captureButton.onPressed, isNotNull);

      // Emit invalid flat/steep tilt (-45°)
      tiltController.add(Right(TiltAngleReading.fromPitch(-45.0)));
      await tester.pump(Duration.zero);
      await tester.pump();

      captureButton = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(captureButton.onPressed, isNull);
    },
  );

  void usePhoneScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> openMath(WidgetTester tester, {Locale? locale}) async {
    usePhoneScreen(tester);
    cubit.switchToStandingMath();
    await tester.pumpWidget(buildTestablePage(locale: locale));
    await tester.pumpAndSettle();
  }

  Future<void> holdPhoneAt(WidgetTester tester, double pitch) async {
    when(() => repository.getCurrentTiltAngle())
        .thenAnswer((_) async => Right(TiltAngleReading.fromPitch(pitch)));
    tiltController.add(Right(TiltAngleReading.fromPitch(pitch)));
    await tester.pump(Duration.zero);
    await tester.pump();
  }

  Future<void> tapAnswer(WidgetTester tester, int value) async {
    for (final String digit in '$value'.split('')) {
      await tester.tap(find.byKey(Key('challenge_math_digit_$digit')));
      await tester.pump();
    }
  }

  testWidgets(
    'math mode offers no text field, so no system keyboard or paste',
    (WidgetTester tester) async {
      await openMath(tester);

      expect(find.byType(TextField), findsNothing);
      expect(find.byType(EditableText), findsNothing);
    },
  );

  testWidgets('no-rug button moves the photo challenge to math', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildTestablePage());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('challenge_switch_to_math_button')));
    await tester.pumpAndSettle();

    expect(cubit.state.mode, ChallengeMode.standingMath);
    expect(find.byKey(const Key('challenge_math_problem')), findsOneWidget);
  });

  testWidgets('every pad key is at least 48 logical pixels', (
    WidgetTester tester,
  ) async {
    await openMath(tester);

    final List<Key> keys = <Key>[
      for (int d = 0; d < 10; d++) Key('challenge_math_digit_$d'),
      const Key('challenge_math_delete'),
      const Key('challenge_math_confirm'),
    ];
    for (final Key key in keys) {
      final Size size = tester.getSize(find.byKey(key));
      expect(size.width, greaterThanOrEqualTo(48), reason: '$key');
      expect(size.height, greaterThanOrEqualTo(48), reason: '$key');
    }
  });

  testWidgets('Arabic shows Arabic-Indic digits on the pad and the answer', (
    WidgetTester tester,
  ) async {
    await openMath(tester, locale: const Locale('ar'));

    await tapAnswer(tester, 70);

    expect(
      find.descendant(
        of: find.byKey(const Key('challenge_math_digit_7')),
        matching: find.text('٧'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('challenge_math_answer')),
        matching: find.text('٧٠'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('challenge_math_problem')),
        matching: find.textContaining(RegExp('[٠-٩]')),
      ),
      findsNWidgets(2),
    );
    expect(find.text('7'), findsNothing);
  });

  for (final (String language, bool firstIsOnTheRight) in <(String, bool)>[
    ('ar', true),
    ('en', false),
  ]) {
    testWidgets('$language puts the first number where reading starts', (
      WidgetTester tester,
    ) async {
      await openMath(tester, locale: Locale(language));

      final Finder numbers = find.descendant(
        of: find.byKey(const Key('challenge_math_problem')),
        matching: find.byType(Text),
      );
      final String first = localizeDigits(
        '${cubit.state.mathProblem!.left}',
        language,
      );
      expect(tester.widget<Text>(numbers.first).data, first);
      expect(
        tester.getCenter(numbers.first).dx > tester.getCenter(numbers.last).dx,
        firstIsOnTheRight,
      );
    });
  }

  testWidgets('English shows Latin digits on the pad and the answer', (
    WidgetTester tester,
  ) async {
    await openMath(tester);

    await tapAnswer(tester, 70);

    expect(
      find.descendant(
        of: find.byKey(const Key('challenge_math_answer')),
        matching: find.text('70'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('an answer at a wrong angle shows the adjust message and keeps '
      'the digits and the problem', (WidgetTester tester) async {
    await openMath(tester);
    await holdPhoneAt(tester, -70);
    final MathProblem shown = cubit.state.mathProblem!;
    await tapAnswer(tester, 42);

    await tester.tap(find.byKey(const Key('challenge_math_confirm')));
    await tester.pumpAndSettle();

    expect(
      find.text('Stand up and adjust the phone, then confirm again.'),
      findsOneWidget,
    );
    expect(cubit.state.mathProblem, shown);
    expect(cubit.state.mathAnswerDigits, '42');
  });

  testWidgets('a wrong answer shows the wrong-answer message', (
    WidgetTester tester,
  ) async {
    await openMath(tester);
    await holdPhoneAt(tester, 5);
    await tapAnswer(tester, 1);

    await tester.tap(find.byKey(const Key('challenge_math_confirm')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Wrong answer'), findsOneWidget);
  });

  testWidgets('solving three problems completes the challenge', (
    WidgetTester tester,
  ) async {
    bool completed = false;
    usePhoneScreen(tester);
    await tester.pumpWidget(
      buildTestablePage(onCompleted: () => completed = true),
    );
    await tester.pumpAndSettle();
    cubit.switchToStandingMath();
    await tester.pumpAndSettle();
    await holdPhoneAt(tester, 5);

    for (int i = 0; i < 3; i++) {
      await tapAnswer(tester, cubit.state.mathProblem!.answer);
      await tester.tap(find.byKey(const Key('challenge_math_confirm')));
      await tester.pumpAndSettle();
    }

    expect(completed, isTrue);
  });

  testWidgets('the delete key removes the last entered digit', (
    WidgetTester tester,
  ) async {
    await openMath(tester);
    await tapAnswer(tester, 85);

    await tester.tap(find.byKey(const Key('challenge_math_delete')));
    await tester.pump();

    expect(cubit.state.mathAnswerDigits, '8');
  });

  testWidgets(
    'torch toggle updates isTorchOn and offline fallback renders scanner',
    (WidgetTester tester) async {
      registerFallbackValue(Uint8List(0));
      when(() => repository.hasRegisteredBathroomBarcode())
          .thenAnswer((_) async => const Right(true));
      when(() => repository.getCurrentTiltAngle())
          .thenAnswer((_) async => Right(TiltAngleReading.fromPitch(5.0)));
      when(
        () => repository.verifyPrayerRugPhoto(
          imageBytes: any(named: 'imageBytes'),
          localeCode: any(named: 'localeCode'),
        ),
      ).thenAnswer(
        (_) async => const Left(Failure.network(message: 'Offline')),
      );

      await tester.pumpWidget(buildTestablePage());
      await tester.pumpAndSettle();

      expect(cubit.state.isTorchOn, isFalse);
      await tester.tap(find.byType(IconButton));
      await tester.pump();
      expect(cubit.state.isTorchOn, isTrue);

      tiltController.add(Right(TiltAngleReading.fromPitch(5.0)));
      await tester.pump(Duration.zero);
      await tester.pump();

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(cubit.state.mode, ChallengeMode.bathroomBarcode);
      expect(find.byKey(const Key('mock-scanner')), findsOneWidget);
    },
  );
}
