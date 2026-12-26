import 'dart:async';

import 'package:fajr_alarm/features/alarm_ringing/presentation/widgets/challenge_session_hold.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/session_fakes.dart';

void main() {
  late FakeRingSessions sessions;

  Future<void> open(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: ChallengeSessionHold(
        sessions: sessions,
        prayer: Prayer.asr,
        scheduledAt: DateTime(2026, 5, 6, 15, 20),
        child: const SizedBox(),
      ),
    ),
  );

  setUp(() => sessions = FakeRingSessions());

  testWidgets('holds the alarm and renews the hold while open', (tester) async {
    await open(tester);
    await tester.pump(const Duration(minutes: 2));

    expect(sessions.calls, ['hold asr', 'hold asr', 'hold asr']);
  });

  testWidgets('reports leaving when the screen is closed', (tester) async {
    await open(tester);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));

    expect(sessions.calls.last, 'leave asr');
  });

  testWidgets('reports leaving when the app is hidden', (tester) async {
    await open(tester);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(minutes: 3));

    expect(sessions.calls, ['hold asr', 'leave asr']);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('claims the lead before every hold', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChallengeSessionHold(
          sessions: sessions,
          prayer: Prayer.asr,
          scheduledAt: DateTime(2026, 5, 6, 15, 20),
          claimLead: () async => sessions.calls.add('claim'),
          child: const SizedBox(),
        ),
      ),
    );
    await tester.pump(const Duration(minutes: 1));

    expect(sessions.calls, ['claim', 'hold asr', 'claim', 'hold asr']);
  });

  testWidgets('does not hold once the screen is left during the claim', (
    tester,
  ) async {
    final claimed = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: ChallengeSessionHold(
          sessions: sessions,
          prayer: Prayer.asr,
          scheduledAt: DateTime(2026, 5, 6, 15, 20),
          claimLead: () => claimed.future,
          child: const SizedBox(),
        ),
      ),
    );
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));

    claimed.complete();
    await tester.pump();

    expect(sessions.calls, ['leave asr']);
  });
}
