import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/alarms_harness.dart';
import '../support/home_app.dart';

const Key _timeRow = Key('sheet_time_row');
const Key _strictnessRow = Key('sheet_strictness_row');
const Key _challengeRow = Key('sheet_challenge_row');

void main() {
  late AlarmsHarness harness;

  setUp(() => harness = AlarmsHarness());

  void store(Prayer prayer, AlarmTiming timing) {
    harness.alarms.alarms[prayer] = PrayerAlarm.defaultFor(prayer)
        .withEnabled(isEnabled: true)
        .withLegacyTiming(timing);
  }

  testWidgets('opens on the time row and keeps one row open', (tester) async {
    await tester.pumpHome(harness);
    await tester.openSheet('asr');
    expect(find.text('By the adhan'), findsOneWidget);

    await tester.tapInSheet(find.byKey(_strictnessRow));

    expect(find.text('By the adhan'), findsNothing);
    expect(find.byKey(const Key('sheet_strictness_medium')), findsOneWidget);
  });

  testWidgets('Fajr strictness is explained and has no choices', (
    tester,
  ) async {
    await tester.pumpHome(harness);
    await tester.openSheet('fajr');

    await tester.tapInSheet(find.byKey(_strictnessRow));

    expect(
      find.text('The Fajr alarm is always strict and its level cannot change.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('sheet_strictness_light')), findsNothing);
  });

  testWidgets('Fajr offers only the photo and barcode challenges', (
    tester,
  ) async {
    await tester.pumpHome(harness);
    await tester.openSheet('fajr');

    await tester.tapInSheet(find.byKey(_challengeRow));

    expect(find.byKey(const Key('sheet_challenge_photo')), findsOneWidget);
    expect(find.byKey(const Key('sheet_challenge_barcode')), findsOneWidget);
    expect(find.byKey(const Key('sheet_challenge_math')), findsNothing);
  });

  testWidgets('raising a light alarm to medium gives the math challenge', (
    tester,
  ) async {
    await tester.pumpHome(harness);
    await tester.openSheet('asr');
    await tester.tapInSheet(find.byKey(_challengeRow));
    expect(
      find.text('The light level has no challenge; the stop button is enough.'),
      findsOneWidget,
    );

    await tester.tapInSheet(find.byKey(_strictnessRow));
    await tester.tapInSheet(find.byKey(const Key('sheet_strictness_medium')));
    await tester.closeSheet();

    final PrayerAlarm asr = harness.alarms.alarms[Prayer.asr]!;
    expect(asr.strictness, AlarmStrictness.medium);
    expect(asr.challenge, AlarmChallenge.math);
  });

  testWidgets('several offset steps are saved once when the sheet closes', (
    tester,
  ) async {
    await tester.pumpHome(harness);
    await tester.openSheet('asr');
    // Faster than the save delay, as a person tapping repeatedly.
    for (final Finder step in [
      find.text('After'),
      find.byKey(const Key('sheet_offset_more')),
      find.byKey(const Key('sheet_offset_more')),
    ]) {
      await tester.tap(step);
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(harness.alarms.saved, isEmpty);
    expect(find.text('25 minutes'), findsOneWidget);

    await tester.closeSheet();

    expect(harness.alarms.saved, hasLength(1));
    expect(
      harness.alarms.alarms[Prayer.asr]!.timing,
      const AlarmTiming.relative(
        direction: AdhanOffsetDirection.after,
        minutes: 25,
      ),
    );
  });

  testWidgets('a far fixed time warns, also with the time row closed', (
    tester,
  ) async {
    final DateTime early = (await harness.adhan(Prayer.asr))
        .subtract(const Duration(hours: 2));
    store(
      Prayer.asr,
      AlarmTiming.fixed(hour: early.hour, minute: early.minute),
    );
    await tester.pumpHome(harness);
    await tester.openSheet('asr');
    final Finder warning = find.textContaining('before the Asr adhan');
    expect(warning, findsOneWidget);

    await tester.tapInSheet(find.byKey(_timeRow));
    expect(warning, findsOneWidget);

    await tester.tapInSheet(find.byKey(_strictnessRow));
    await tester.tapInSheet(find.byKey(const Key('sheet_strictness_medium')));
    await tester.closeSheet();
    expect(
      harness.alarms.alarms[Prayer.asr]!.strictness,
      AlarmStrictness.medium,
    );
  });

  testWidgets('warns when another alarm is under 15 minutes away', (
    tester,
  ) async {
    store(Prayer.asr, const AlarmTiming.fixed(hour: 14, minute: 0));
    store(Prayer.maghrib, const AlarmTiming.fixed(hour: 14, minute: 10));
    await tester.pumpHome(harness);

    await tester.openSheet('asr');

    expect(
      find.text('Less than 15 minutes from the Maghrib alarm.'),
      findsOneWidget,
    );
  });

  testWidgets('a close alarm warns without blocking the change', (
    tester,
  ) async {
    store(Prayer.asr, const AlarmTiming.fixed(hour: 14, minute: 0));
    store(Prayer.maghrib, const AlarmTiming.fixed(hour: 14, minute: 10));
    await tester.pumpHome(harness);
    await tester.openSheet('asr');

    await tester.tapInSheet(find.byKey(_strictnessRow));
    await tester.tapInSheet(find.byKey(const Key('sheet_strictness_medium')));
    await tester.closeSheet();

    expect(
      harness.alarms.alarms[Prayer.asr]!.strictness,
      AlarmStrictness.medium,
    );
  });

  testWidgets('leaving the screen with an unsaved step still saves it', (
    tester,
  ) async {
    final cubit = await tester.pumpHome(harness);
    await tester.openSheet('asr');
    await tester.tap(find.text('After'));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    await cubit.close();

    expect(harness.alarms.saved, hasLength(1));
  });

  testWidgets('an old Fajr offset is shown and kept through other edits', (
    tester,
  ) async {
    store(
      Prayer.fajr,
      const AlarmTiming.relative(
        direction: AdhanOffsetDirection.before,
        minutes: 90,
      ),
    );
    await tester.pumpHome(harness);
    await tester.openSheet('fajr');
    expect(find.text('90 minutes'), findsOneWidget);

    await tester.tapInSheet(find.byKey(_challengeRow));
    await tester.tapInSheet(find.byKey(const Key('sheet_challenge_barcode')));
    await tester.closeSheet();

    final PrayerAlarm fajr = harness.alarms.alarms[Prayer.fajr]!;
    expect(fajr.challenge, AlarmChallenge.barcode);
    expect(
      fajr.timing,
      const AlarmTiming.relative(
        direction: AdhanOffsetDirection.before,
        minutes: 90,
      ),
    );
  });

  testWidgets('a failed save is reported inside the sheet', (tester) async {
    await tester.pumpHome(harness);
    await tester.openSheet('asr');
    harness.alarms.saveFailure = const Failure.cache(message: 'x');

    await tester.tapInSheet(find.byKey(const Key('sheet_alarm_switch')));

    expect(
      find.text('An unexpected error occurred. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('the Pre-Fajr lock is explained and refuses a Fajr change', (
    tester,
  ) async {
    harness.now = DateTime(2026, 5, 2, 1);
    await harness.cubit().load();
    harness.now = harness.schedule.nextAlarm!.subtract(
      const Duration(minutes: 10),
    );
    await tester.pumpHome(harness);
    await tester.openSheet('fajr');

    await tester.tapInSheet(find.byKey(const Key('sheet_alarm_switch')));

    expect(find.textContaining('locked from 30 minutes'), findsWidgets);
    expect(harness.alarms.saved, isEmpty);
  });

  testWidgets('fits twice the text size on a narrow phone', (tester) async {
    store(Prayer.asr, const AlarmTiming.fixed(hour: 2, minute: 0));
    await tester.pumpHome(
      harness,
      locale: const Locale('ar'),
      size: const Size(320, 700),
      textScale: 2,
    );
    await tester.openSheet('asr');
    for (final Key row in const [_strictnessRow, _challengeRow, _timeRow]) {
      await tester.tapInSheet(find.byKey(row));
      expect(tester.takeException(), isNull, reason: '$row');
    }
  });
}
