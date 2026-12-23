import 'package:fajr_alarm/core/l10n/app_localization_delegates.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/prayer_result.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/get_other_prayer_summaries_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/cubit/other_prayers_stats_cubit.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/widgets/other_prayers_stats_card.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_fakes.dart';

void main() {
  late InMemoryPrayerResultRepository history;
  final now = DateTime(2026, 12, 23, 18);

  setUp(() => history = InMemoryPrayerResultRepository());

  void addAsr({required int completed, required int missed}) {
    for (var i = 0; i < completed + missed; i++) {
      history.add(
        PrayerResult(
          prayer: Prayer.asr,
          scheduledAt: DateTime(2026, 12, 22 - i, 14),
          outcome: i < completed ? AlarmOutcome.completed : AlarmOutcome.missed,
        ),
      );
    }
  }

  Future<void> pumpCard(
    WidgetTester tester, {
    String locale = 'ar',
    ThemeData? theme,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(locale),
        theme: theme,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: OtherPrayersStatsCard(
              createCubit: () => OtherPrayersStatsCubit(
                GetOtherPrayerSummariesUseCase(
                  results: history,
                  now: () => now,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows a line with Arabic digits', (tester) async {
    addAsr(completed: 12, missed: 3);

    await pumpCard(tester);

    expect(find.text('بقية الصلوات'), findsOneWidget);
    expect(find.text('العصر: تم ١٢ من ١٥'), findsOneWidget);
  });

  testWidgets('shows the line in English', (tester) async {
    addAsr(completed: 12, missed: 3);

    await pumpCard(tester, locale: 'en');

    expect(find.text('Other prayers'), findsOneWidget);
    expect(find.text('Asr: completed 12 of 15'), findsOneWidget);
  });

  testWidgets('says so when there is nothing to show', (tester) async {
    await pumpCard(tester, locale: 'en');

    expect(
      find.text('No results for other prayers in the last 30 days.'),
      findsOneWidget,
    );
  });

  testWidgets('says so when the history cannot be read', (tester) async {
    history.failure = const Failure.cache(message: 'disk');

    await pumpCard(tester, locale: 'en');

    expect(
      find.text("Could not load the other prayers' statistics."),
      findsOneWidget,
    );
  });

  testWidgets('the title is announced as a header', (tester) async {
    final handle = tester.ensureSemantics();

    await pumpCard(tester, locale: 'en');

    expect(
      tester.getSemantics(find.text('Other prayers')),
      isSemantics(isHeader: true),
    );
    handle.dispose();
  });

  for (final brightness in Brightness.values) {
    testWidgets('fits 375 px at 2x text in ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(375, 667);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addAsr(completed: 12, missed: 3);

      await pumpCard(
        tester,
        textScale: 2,
        theme: ThemeData(brightness: brightness),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('العصر: تم ١٢ من ١٥'), findsOneWidget);
    });
  }
}
