import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/router/app_router.dart';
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
}
