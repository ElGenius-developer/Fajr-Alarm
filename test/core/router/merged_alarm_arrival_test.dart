import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/router/app_router.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/deferred_alarm_triggers.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/challenge_verification/support/light_fakes.dart';
import 'merged_alarm_harness.dart';

void main() {
  late MergedAlarmHarness app;

  setUp(() async {
    app = MergedAlarmHarness();
    await app.register();
  });

  tearDown(() => sl.reset());

  testWidgets('an alarm arriving on a ringing one rings again as one', (
    tester,
  ) async {
    await app.pump(tester);
    await app.ring(tester, app.fire(app.due(Prayer.dhuhr, app.noon)));
    final String? startedAt = app.location.queryParameters['startedAt'];

    await app.ring(
      tester,
      app.fire(app.due(Prayer.asr, app.later, AlarmStrictness.medium)),
    );

    expect(app.location.queryParameters['prayer'], 'dhuhr');
    expect(app.mergedOnScreen, [Prayer.asr]);
    expect(app.location.queryParameters['startedAt'], startedAt);
    expect(app.platform.rung, [Prayer.dhuhr, Prayer.dhuhr]);
  });

  testWidgets('a snoozed strict alarm rings at once when a light one joins', (
    tester,
  ) async {
    await app.pump(tester);
    final dhuhr = app.due(Prayer.dhuhr, app.noon);
    await app.ring(tester, app.fire(dhuhr));
    await tester.tap(find.byIcon(Icons.snooze));
    await app.settle(tester);
    app.native.due.clear();
    app.native.add(dhuhr, snoozeUsed: true);
    app.platform.rung.clear();

    await app.ring(
      tester,
      app.fire(app.due(Prayer.asr, app.later, AlarmStrictness.light)),
    );

    expect(app.platform.rung, contains(Prayer.dhuhr));
    expect(app.location.queryParameters['snoozeUsed'], 'true');
    expect(find.text('Snooze (5 min)'), findsNothing);
  });

  testWidgets('a repeated ring of the same alarm leaves the screen alone', (
    tester,
  ) async {
    await app.pump(tester);
    final dhuhr = app.fire(app.due(Prayer.dhuhr, app.noon));
    await app.ring(tester, dhuhr);
    final Uri before = app.location;

    await app.ring(tester, dhuhr);

    expect(app.location, before);
    expect(app.platform.rung, [Prayer.dhuhr]);
  });

  testWidgets('a stricter alarm takes the lead and keeps the first one', (
    tester,
  ) async {
    await app.pump(tester);
    await app.ring(
      tester,
      app.fire(app.due(Prayer.asr, app.noon, AlarmStrictness.light)),
    );

    await app.ring(tester, app.fire(app.due(Prayer.maghrib, app.later)));

    expect(app.location.queryParameters['prayer'], 'maghrib');
    expect(app.mergedOnScreen, [Prayer.asr]);
    expect(sl<DeferredAlarmTriggers>().takeNext(), isNull);
  });

  testWidgets('two triggers at once end up on one screen', (tester) async {
    await app.pump(tester);
    final dhuhr = app.fire(
      app.due(Prayer.dhuhr, app.noon, AlarmStrictness.medium),
    );
    final asr = app.fire(app.due(Prayer.asr, app.later));
    final maghrib = app.fire(
      app.due(Prayer.maghrib, app.latest, AlarmStrictness.light),
    );

    final first = showOrDeferAlarm(app.router, dhuhr);
    final second = showOrDeferAlarm(app.router, asr);
    final third = showOrDeferAlarm(app.router, maghrib);
    await app.settle(tester);
    await Future.wait<void>([first, second, third]);

    expect(app.location.queryParameters['prayer'], 'asr');
    expect(app.mergedOnScreen, [Prayer.dhuhr, Prayer.maghrib]);
  });

  testWidgets('a strict alarm is not lost when merging fails', (tester) async {
    await app.pump(tester);
    await app.ring(tester, app.fire(app.due(Prayer.dhuhr, app.noon)));
    app.native.failsToAbsorb = true;

    await app.ring(tester, app.fire(app.due(Prayer.asr, app.later)));

    expect(app.location.queryParameters['prayer'], 'dhuhr');
    expect(sl<DeferredAlarmTriggers>().takeNext()?.prayer, Prayer.asr);
  });

  testWidgets('a dry run on screen takes nothing in', (tester) async {
    await app.pump(tester);
    await app.ring(
      tester,
      app.triggerOf(app.due(Prayer.fajr, app.noon), isDryRun: true),
    );

    await app.ring(tester, app.fire(app.due(Prayer.asr, app.later)));

    expect(app.mergedOnScreen, isEmpty);
    expect(app.native.absorbed, isEmpty);
    expect(sl<DeferredAlarmTriggers>().takeNext()?.prayer, Prayer.asr);
  });

  group('when the app comes to the front without a trigger', () {
    testWidgets('alarms due side by side open as one', (tester) async {
      await app.pump(tester);
      app
        ..fire(app.due(Prayer.dhuhr, app.noon, AlarmStrictness.light))
        ..fire(app.due(Prayer.asr, app.later, AlarmStrictness.medium));

      final bool isOpened = await showDueAlarms(app.router);
      await app.settle(tester);

      expect(isOpened, isTrue);
      expect(app.location.queryParameters['prayer'], 'asr');
      expect(app.mergedOnScreen, [Prayer.dhuhr]);
    });

    testWidgets('a single due alarm stays on the home card', (tester) async {
      await app.pump(tester);
      app.fire(app.due(Prayer.dhuhr, app.noon));

      final bool isOpened = await showDueAlarms(app.router);

      expect(isOpened, isFalse);
      expect(app.location.path, AppRoutes.schedule);
    });
  });

  group('with a challenge open', () {
    Future<void> openDhuhrChallenge(WidgetTester tester) async {
      await app.pump(tester);
      await app.ring(tester, app.fire(app.due(Prayer.dhuhr, app.noon)));
      await app.openChallenge(tester);
    }

    testWidgets('a lighter alarm merges silently and ends with it', (
      tester,
    ) async {
      await openDhuhrChallenge(tester);
      final Uri challenge = app.location;
      app.platform.rung.clear();

      await app.ring(
        tester,
        app.fire(app.due(Prayer.asr, app.later, AlarmStrictness.medium)),
      );

      expect(app.location, challenge);
      expect(app.platform.rung, isEmpty);

      await app.passChallenge(tester);

      expect(app.platform.ended, [Prayer.asr, Prayer.dhuhr]);
      expect(app.outcomes.records.map((r) => r.$1), [Prayer.dhuhr, Prayer.asr]);
      expect(app.path, AppRoutes.schedule);
      await app.drain(tester);
    });

    testWidgets('a queued ring of a merged alarm is not shown after it', (
      tester,
    ) async {
      await openDhuhrChallenge(tester);
      final asr = app.fire(app.due(Prayer.asr, app.later));
      await app.ring(tester, asr);
      app.platform.pending.addAll([asr, asr]);

      await app.passChallenge(tester);

      expect(app.path, AppRoutes.schedule);
      expect(app.platform.pending, isEmpty);
      await app.drain(tester);
    });

    testWidgets('Fajr waits, then rings once the open one ends', (
      tester,
    ) async {
      await openDhuhrChallenge(tester);
      final Uri challenge = app.location;

      await app.ring(tester, app.fire(app.due(Prayer.fajr, app.later)));

      expect(app.location, challenge);
      expect(app.native.absorbed, isEmpty);

      await app.passChallenge(tester);

      expect(app.platform.ended, [Prayer.dhuhr]);
      expect(app.location.queryParameters['prayer'], 'fajr');
      expect(app.mergedOnScreen, isEmpty);
      await app.drain(tester);
    });
  });

  group('completing a group with Fajr in it', () {
    testWidgets('counts the streak once and each prayer on its own', (
      tester,
    ) async {
      await app.pump(tester);
      app.fire(app.due(Prayer.dhuhr, app.noon));
      await app.ring(tester, app.fire(app.due(Prayer.fajr, app.later)));
      await app.openChallenge(tester);

      await app.passChallenge(tester);

      expect(app.settings.stats.currentStreak, 1);
      expect(app.settings.stats.totalAlarms, 1);
      expect(app.outcomes.records.map((r) => r.$1), [
        Prayer.fajr,
        Prayer.dhuhr,
      ]);
      await app.drain(tester);
    });

    testWidgets('by emergency override uses one unit of the quota', (
      tester,
    ) async {
      await app.pump(tester);
      app.fire(app.due(Prayer.dhuhr, app.noon));
      await app.ring(tester, app.fire(app.due(Prayer.fajr, app.later)));

      await finalizeEmergencyOverride(
        isDryRun: false,
        scheduledAt: app.later,
        merged: mergedOfLocation(app.location),
      );

      expect(app.settings.settings.emergencyQuotaUsed, 1);
      expect(app.settings.stats.totalAlarms, 1);
      expect(app.outcomes.records.map((r) => (r.$1, r.$3.name)), [
        (Prayer.fajr, 'overridden'),
        (Prayer.dhuhr, 'overridden'),
      ]);
    });
  });

  group('a light check during the snooze', () {
    Future<void> openCheck(WidgetTester tester) async {
      await app.pump(tester);
      app.fire(app.due(Prayer.asr, app.noon, AlarmStrictness.light));
      await app.ring(tester, app.fire(app.due(Prayer.dhuhr, app.later)));
      await tester.tap(find.byIcon(Icons.snooze));
      await app.settle(tester);
      await app.openChallenge(tester);
    }

    Future<void> pass(WidgetTester tester) async {
      app.camera.frames(flatGrid(200));
      await app.settle(tester);
    }

    testWidgets('ends the whole group', (tester) async {
      await openCheck(tester);

      await pass(tester);

      expect(app.platform.ended, [Prayer.asr, Prayer.dhuhr]);
      expect(app.path, AppRoutes.schedule);
    });

    testWidgets('takes in an alarm that arrives during it', (tester) async {
      await openCheck(tester);

      await app.ring(
        tester,
        app.fire(app.due(Prayer.maghrib, app.latest, AlarmStrictness.medium)),
      );
      expect(app.path, AppRoutes.lightCheck);
      await pass(tester);

      expect(app.platform.ended, [Prayer.asr, Prayer.maghrib, Prayer.dhuhr]);
      expect(app.path, AppRoutes.schedule);
    });

    testWidgets('left unfinished rings everything that is due', (tester) async {
      await openCheck(tester);
      await app.ring(
        tester,
        app.fire(app.due(Prayer.maghrib, app.latest, AlarmStrictness.medium)),
      );
      app.platform.rung.clear();

      await tester.pageBack();
      await app.settle(tester);

      expect(app.path, AppRoutes.alarmRinging);
      expect(app.mergedOnScreen, [Prayer.asr, Prayer.maghrib]);
      expect(app.platform.rung, contains(Prayer.dhuhr));
      expect(app.platform.ended, isEmpty);
    });
  });

  group('when native code made the open alarm a member by itself', () {
    Future<void> openDhuhrChallenge(
      WidgetTester tester, [
      AlarmStrictness strictness = AlarmStrictness.strict,
    ]) async {
      await app.pump(tester);
      await app.ring(
        tester,
        app.fire(app.due(Prayer.dhuhr, app.noon, strictness)),
      );
      await app.openChallenge(tester);
    }

    testWidgets('an equal newcomer still ends with the open challenge', (
      tester,
    ) async {
      await openDhuhrChallenge(tester);
      final Uri challenge = app.location;
      final asr = app.due(Prayer.asr, app.later);
      app.native.mergeByItself(asr);

      await app.ring(tester, app.triggerOf(asr));

      expect(app.location, challenge);
      expect(app.native.due.single.prayer, Prayer.dhuhr);
      expect(sl<DeferredAlarmTriggers>().takeNext(), isNull);

      await app.passChallenge(tester);

      expect(app.platform.ended, [Prayer.asr, Prayer.dhuhr]);
      expect(app.path, AppRoutes.schedule);
      await app.drain(tester);
    });

    testWidgets('completion ends it even when its trigger never came', (
      tester,
    ) async {
      await openDhuhrChallenge(tester);
      app.native.mergeByItself(app.due(Prayer.asr, app.later));

      await app.passChallenge(tester);

      expect(app.platform.ended, [Prayer.asr, Prayer.dhuhr]);
      expect(app.outcomes.records.map((r) => r.$1), [Prayer.dhuhr, Prayer.asr]);
      await app.drain(tester);
    });

    testWidgets('a lead that outranks the open one is left to ring', (
      tester,
    ) async {
      await openDhuhrChallenge(tester);
      final fajr = app.due(Prayer.fajr, app.later);
      app.native.mergeByItself(fajr);
      await app.ring(tester, app.triggerOf(fajr));

      await app.passChallenge(tester);

      expect(app.platform.ended, [Prayer.dhuhr]);
      expect(app.location.queryParameters['prayer'], 'fajr');
      expect(app.mergedOnScreen, isEmpty);
      await app.drain(tester);
    });

    testWidgets('opening a medium challenge takes the lead before holding it', (
      tester,
    ) async {
      await app.pump(tester);
      await app.ring(
        tester,
        app.fire(app.due(Prayer.dhuhr, app.noon, AlarmStrictness.medium)),
      );
      app.native.mergeByItself(
        app.due(Prayer.asr, app.later, AlarmStrictness.medium),
      );

      await app.openChallenge(tester);

      expect(app.leadsAtHold.first, [Prayer.dhuhr]);
      await app.drain(tester);
    });

    testWidgets('opening a light check takes the lead for the checked one', (
      tester,
    ) async {
      await app.pump(tester);
      await app.ring(tester, app.fire(app.due(Prayer.dhuhr, app.noon)));
      await tester.tap(find.byIcon(Icons.snooze));
      await app.settle(tester);
      app.native.mergeByItself(app.due(Prayer.asr, app.later));

      await app.openChallenge(tester);

      expect(app.path, AppRoutes.lightCheck);
      expect(app.native.due.single.prayer, Prayer.dhuhr);
    });

    testWidgets('a push about the snoozed alarm keeps the light check', (
      tester,
    ) async {
      final dhuhr = app.due(Prayer.dhuhr, app.noon);
      await app.pump(tester);
      await app.ring(tester, app.fire(dhuhr));
      await tester.tap(find.byIcon(Icons.snooze));
      await app.settle(tester);
      await app.openChallenge(tester);
      app.native.due.clear();
      app.native.add(dhuhr, state: ActiveAlarmState.snoozed);

      await app.ring(tester, app.triggerOf(dhuhr));
      app.camera.frames(flatGrid(10));
      await app.settle(tester);

      expect(find.byKey(const Key('light_check_retry_button')), findsOneWidget);
    });
  });

  testWidgets('a push about the lead on screen adds what native merged', (
    tester,
  ) async {
    await app.pump(tester);
    final dhuhr = app.fire(app.due(Prayer.dhuhr, app.noon));
    await app.ring(tester, dhuhr);
    app.native.mergeByItself(
      app.due(Prayer.asr, app.later, AlarmStrictness.light),
    );

    await app.ring(tester, dhuhr);

    expect(app.mergedOnScreen, [Prayer.asr]);
    expect(find.text('Dhuhr and Asr alarm'), findsOneWidget);
  });

  group('the emergency override of an alarm native code made a member', () {
    testWidgets('ends and records the whole group for one unit', (
      tester,
    ) async {
      await app.pump(tester);
      await app.ring(tester, app.fire(app.due(Prayer.dhuhr, app.noon)));
      app.native.mergeByItself(app.due(Prayer.asr, app.later));

      await app.holdEmergencyButton(tester);

      expect(app.platform.ended, [Prayer.asr, Prayer.dhuhr]);
      expect(app.outcomes.records.map((r) => (r.$1, r.$3.name)), [
        (Prayer.dhuhr, 'overridden'),
        (Prayer.asr, 'overridden'),
      ]);
      expect(app.settings.settings.emergencyQuotaUsed, 1);
      expect(app.path, AppRoutes.schedule);
    });
  });

  group('after a group ends', () {
    testWidgets('none of three alarms rings again', (tester) async {
      await app.pump(tester);
      await app.ring(
        tester,
        app.fire(app.due(Prayer.dhuhr, app.noon, AlarmStrictness.medium)),
      );
      await app.openChallenge(tester);
      await app.ring(tester, app.fire(app.due(Prayer.asr, app.later)));
      await app.ring(tester, app.fire(app.due(Prayer.maghrib, app.latest)));

      await app.passChallenge(tester);
      expect(app.location.queryParameters['prayer'], 'maghrib');
      await app.openChallenge(tester);
      await app.passChallenge(tester);

      expect(app.path, AppRoutes.schedule);
      await app.drain(tester);
    });

    testWidgets('a ring handled after the success does not reopen it', (
      tester,
    ) async {
      await app.pump(tester);
      final asr = app.fire(app.due(Prayer.asr, app.noon));
      await app.ring(tester, asr);
      await app.openChallenge(tester);
      await app.passChallenge(tester);

      await app.ring(tester, asr);

      expect(app.path, AppRoutes.schedule);
      await app.drain(tester);
    });

    testWidgets('an ended alarm native code still holds as due rings', (
      tester,
    ) async {
      await app.pump(tester);
      final asr = app.due(Prayer.asr, app.noon);
      await app.ring(tester, app.fire(asr));
      await app.openChallenge(tester);
      await app.passChallenge(tester);

      await app.ring(tester, app.fire(asr));

      expect(app.path, AppRoutes.alarmRinging);
      await app.drain(tester);
    });

    testWidgets('two alarms kept behind a test alarm ring once', (
      tester,
    ) async {
      await app.pump(tester);
      await app.ring(
        tester,
        app.triggerOf(app.due(Prayer.fajr, app.noon), isDryRun: true),
      );
      await app.ring(tester, app.fire(app.due(Prayer.asr, app.later)));
      await app.ring(tester, app.fire(app.due(Prayer.maghrib, app.latest)));

      final first = await locationAfterAlarm();

      expect(Uri.parse(first).queryParameters['prayer'], 'maghrib');
      expect(sl<DeferredAlarmTriggers>().takeNext(), isNull);
    });

    for (final (name, readFails, expected) in [
      ('a kept alarm that is no longer due stays closed', false, '/'),
      ('a kept alarm rings when native cannot be read', true, '/alarm-ringing'),
    ]) {
      testWidgets(name, (tester) async {
        sl<DeferredAlarmTriggers>().add(
          app.triggerOf(app.due(Prayer.asr, app.noon)),
        );
        app.native.failsToRead = readFails;

        final next = await locationAfterAlarm();

        expect(Uri.parse(next).path, expected);
      });
    }
  });
}
