import 'dart:async';

import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/core/l10n/app_localization_delegates.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/light_evaluator.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/measure_light_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/light_check_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/widgets/light_check_view.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/light_fakes.dart';

const Key _retry = Key('light_check_retry_button');
const Key _full = Key('light_check_full_challenge_button');

void main() {
  late FakeLightCheckRepository repository;
  late LightCheckCubit cubit;
  late int passed;
  late int full;

  setUp(() {
    repository = FakeLightCheckRepository();
    cubit = LightCheckCubit(
      measureLight: MeasureLightUseCase(repository, const LightEvaluator()),
    );
    passed = 0;
    full = 0;
  });

  Future<void> pumpView(
    WidgetTester tester, {
    bool showMeasurements = false,
    Locale locale = const Locale('en'),
    Brightness brightness = Brightness.light,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Not awaited: the future belongs to the test's fake zone, which no longer
    // runs during tear-down.
    addTearDown(() => unawaited(cubit.close()));
    await tester.pumpWidget(
      MaterialApp(
        theme: brightness == Brightness.dark
            ? AppTheme.dark()
            : AppTheme.light(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: BlocProvider<LightCheckCubit>.value(
            value: cubit,
            child: LightCheckView(
              onPassed: () => passed++,
              onFullChallenge: () => full++,
              showMeasurements: showMeasurements,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> measure(WidgetTester tester, int luma) async {
    repository.frames(flatGrid(luma));
    await tester.pump();
    await tester.pump();
  }

  Future<void> retry(WidgetTester tester) async {
    await tester.tap(find.byKey(_retry));
    await tester.pump();
  }

  testWidgets('starts measuring as soon as it is shown', (
    WidgetTester tester,
  ) async {
    await pumpView(tester);

    expect(repository.isWatching, isTrue);
    expect(find.text('Measuring the light…'), findsOneWidget);
    expect(find.byKey(_retry), findsNothing);
    await measure(tester, 120);
  });

  testWidgets('reports a pass once', (WidgetTester tester) async {
    await pumpView(tester);
    await measure(tester, 120);

    expect(passed, 1);
    expect(find.text('Light check passed.'), findsOneWidget);
    expect(find.byKey(_retry), findsNothing);
  });

  testWidgets('offers the full challenge only after the second failure', (
    WidgetTester tester,
  ) async {
    await pumpView(tester);
    await measure(tester, 10);
    expect(find.byKey(_full), findsNothing);

    await retry(tester);
    await measure(tester, 10);
    await tester.tap(find.byKey(_full));

    expect(full, 1);
    expect(find.byKey(_retry), findsOneWidget);
  });

  testWidgets('explains a denied permission and offers the full challenge', (
    WidgetTester tester,
  ) async {
    await pumpView(tester);
    repository.fail(const Failure.permission(message: 'denied'));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Camera access is off'), findsOneWidget);
    expect(find.byKey(_full), findsOneWidget);
  });

  testWidgets('never shows a spinner when no frame arrives', (
    WidgetTester tester,
  ) async {
    await pumpView(tester);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('could not be started'), findsOneWidget);
    expect(find.byKey(_full), findsOneWidget);
  });

  for (final (bool shown, Matcher matcher) in <(bool, Matcher)>[
    (true, findsOneWidget),
    (false, findsNothing),
  ]) {
    testWidgets('shows the measured values: $shown', (
      WidgetTester tester,
    ) async {
      await pumpView(tester, showMeasurements: shown);
      await measure(tester, 10);

      expect(find.text('Median brightness: 10 (minimum 60)'), matcher);
      expect(find.text('Lit areas: 0% (minimum 70%)'), matcher);
    });
  }

  testWidgets('uses Arabic digits for the measured values', (
    WidgetTester tester,
  ) async {
    await pumpView(tester, showMeasurements: true, locale: const Locale('ar'));
    await measure(tester, 10);

    expect(find.textContaining('١٠'), findsOneWidget);
  });

  for (final Locale locale in AppLocalizations.supportedLocales) {
    for (final Brightness brightness in Brightness.values) {
      testWidgets('fits 375px with large text (${locale.languageCode} '
          '${brightness.name})', (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        await pumpView(
          tester,
          showMeasurements: true,
          locale: locale,
          brightness: brightness,
          textScale: 2,
        );
        await measure(tester, 10);
        await retry(tester);
        await measure(tester, 10);

        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        semantics.dispose();
      });
    }
  }
}
