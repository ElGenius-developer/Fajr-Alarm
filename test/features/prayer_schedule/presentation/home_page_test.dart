import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/active_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/prayer_alarm_row.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/prayer_switch.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/alarms_harness.dart';
import '../support/home_app.dart';

double _contrast(Color a, Color b) {
  final double first = a.computeLuminance() + 0.05;
  final double second = b.computeLuminance() + 0.05;
  return first > second ? first / second : second / first;
}

void main() {
  late AlarmsHarness harness;

  setUp(() => harness = AlarmsHarness());

  testWidgets('lists all six alarms with Jumuah after Dhuhr', (tester) async {
    await tester.pumpHome(harness, locale: const Locale('ar'));

    final List<double> tops = <double>[
      for (final String prayer in [
        'fajr',
        'dhuhr',
        'jumuah',
        'asr',
        'maghrib',
        'isha',
      ])
        tester.getTopLeft(find.byKey(Key('home_alarm_row_$prayer'))).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('منبهات الصلاة'), findsOneWidget);
    expect(find.text('الجمعة'), findsWidgets);
  });

  testWidgets('each row is read as one button with its whole state', (
    tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpHome(harness);

    final SemanticsNode row = tester.getSemantics(
      find.byKey(const Key('home_alarm_row_asr')),
    );
    expect(row, isSemantics(isButton: true));
    expect(row.label, startsWith('Asr alarm, At the adhan, Light, '));
    semantics.dispose();
  });

  testWidgets('strictness is marked by one, two or three bars', (tester) async {
    harness.alarms.alarms[Prayer.asr] = PrayerAlarm.defaultFor(Prayer.asr)
        .withStrictness(AlarmStrictness.medium)
        .getOrElse((f) => throw StateError('$f'));
    await tester.pumpHome(harness);

    int bars(String prayer) => find
        .descendant(
          of: find.ancestor(
            of: find.byKey(Key('home_alarm_row_$prayer')),
            matching: find.byType(PrayerAlarmRow),
          ),
          matching: find.byWidgetPredicate(
            (w) => '${w.key}'.contains('strictness_bar_on'),
          ),
        )
        .evaluate()
        .length;

    expect([bars('dhuhr'), bars('asr'), bars('fajr')], [1, 2, 3]);
  });

  testWidgets('turning a switch on stores the alarm', (tester) async {
    await tester.pumpHome(harness);

    await tester.tap(find.byKey(const Key('home_alarm_switch_asr')));
    await tester.pumpAndSettle();

    expect(harness.alarms.alarms[Prayer.asr]!.isEnabled, isTrue);
  });

  testWidgets('a failed save shows a message and the switch goes back', (
    tester,
  ) async {
    await tester.pumpHome(harness);
    harness.alarms.saveFailure = const Failure.cache(message: 'x');

    await tester.tap(find.byKey(const Key('home_alarm_switch_asr')));
    await tester.pumpAndSettle();

    expect(
      find.text('An unexpected error occurred. Please try again.'),
      findsOneWidget,
    );
    final PrayerSwitch asr = tester.widget(
      find.byKey(const Key('home_alarm_switch_asr')),
    );
    expect(asr.value, isFalse);
  });

  testWidgets('switches are labelled, toggled and at least 48 high', (
    tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpHome(harness);

    final Finder fajr = find.byKey(const Key('home_alarm_switch_fajr'));
    expect(tester.getSize(fajr).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(fajr).width, greaterThanOrEqualTo(48));
    expect(
      tester.getSemantics(fajr),
      isSemantics(label: 'Turn on Fajr alarm', isToggled: true),
    );
    semantics.dispose();
  });

  test('the off switch outline reaches 3:1 on every theme', () {
    for (final AppDesignStyle style in AppDesignStyle.values) {
      for (final Brightness brightness in Brightness.values) {
        final FajrDesignTokens tokens = AppTheme.tokensFor(style, brightness);
        final Color card = Color.alphaBlend(tokens.surface, tokens.canvas);

        expect(
          _contrast(PrayerSwitch.offOutline(tokens), card),
          greaterThanOrEqualTo(3),
          reason: '$style $brightness',
        );
      }
    }
  });

  testWidgets('the last row scrolls clear of the bottom safe area', (
    tester,
  ) async {
    await tester.pumpHome(
      harness,
      size: const Size(375, 500),
      safeArea: const EdgeInsets.only(bottom: 34),
    );

    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(
      tester.getBottomLeft(find.byKey(const Key('home_alarm_row_isha'))).dy,
      lessThanOrEqualTo(500 - 34),
    );
  });

  testWidgets('fits twice the text size on a narrow phone', (tester) async {
    await tester.pumpHome(
      harness,
      locale: const Locale('ar'),
      size: const Size(320, 700),
      textScale: 2,
      activeAlarms: FakeActiveAlarmSource(
        ActiveAlarm(
          prayers: const [Prayer.fajr, Prayer.dhuhr],
          phase: ActiveAlarmPhase.snoozed,
          strictness: AlarmStrictness.strict,
          countdownEndsAt: harness.now.add(const Duration(minutes: 3)),
          onStartChallenge: () {},
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  group('active alarm card', () {
    testWidgets('counts down and starts the challenge', (tester) async {
      var started = 0;
      var now = harness.now;
      await tester.pumpHome(
        harness,
        now: () => now,
        activeAlarms: FakeActiveAlarmSource(
          ActiveAlarm(
            prayers: const [Prayer.fajr],
            phase: ActiveAlarmPhase.snoozed,
            strictness: AlarmStrictness.strict,
            countdownEndsAt: now.add(const Duration(minutes: 3, seconds: 12)),
            onStartChallenge: () => started++,
          ),
        ),
      );
      expect(find.text('Fajr alarm is snoozed'), findsOneWidget);
      expect(find.text('3:12'), findsOneWidget);

      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('3:11'), findsOneWidget);

      await tester.tap(find.byKey(const Key('home_start_challenge_button')));
      expect(started, 1);
    });

    testWidgets('names both prayers of a merged ringing alarm', (tester) async {
      await tester.pumpHome(
        harness,
        activeAlarms: FakeActiveAlarmSource(
          const ActiveAlarm(
            prayers: [Prayer.fajr, Prayer.dhuhr],
            phase: ActiveAlarmPhase.ringing,
            strictness: AlarmStrictness.strict,
          ),
        ),
      );

      expect(find.text('Fajr and Dhuhr alarm is ringing'), findsOneWidget);
      expect(
        find.byKey(const Key('home_start_challenge_button')),
        findsNothing,
      );
    });

    testWidgets('stops a light alarm and shows no light check hint', (
      tester,
    ) async {
      var stopped = 0;
      await tester.pumpHome(
        harness,
        activeAlarms: FakeActiveAlarmSource(
          ActiveAlarm(
            prayers: const [Prayer.asr],
            phase: ActiveAlarmPhase.snoozed,
            strictness: AlarmStrictness.light,
            onStop: () => stopped++,
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('home_stop_alarm_button')));

      expect(stopped, 1);
      expect(find.textContaining('light'), findsNothing);
    });

    testWidgets('is absent when no alarm is active', (tester) async {
      await tester.pumpHome(harness);

      expect(find.textContaining('snoozed'), findsNothing);
      expect(find.textContaining('ringing'), findsNothing);
    });
  });
}
