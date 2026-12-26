import 'package:bloc_test/bloc_test.dart';
import 'package:fajr_alarm/core/time/monotonic_clock.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/complete_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/emergency_override_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/snooze_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/start_relentless_ringing_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_bloc.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_event.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_state.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/recording_platform.dart';
import '../../support/session_fakes.dart';

/// Any native call other than the ones listed throws, so a medium or light
/// alarm that rang or pinned from Dart fails the test.
class SilentPlatform extends Fake implements AlarmPlatformRepository {}

void main() {
  final at = DateTime(2026, 5, 6, 15, 20);
  late FakeRingSessions sessions;
  late FakeActiveAlarms activeAlarms;

  AlarmRingingBloc build([AlarmPlatformRepository? ringing]) {
    final platform = ringing ?? SilentPlatform();
    return AlarmRingingBloc(
      clock: SystemMonotonicClock(),
      platformRepository: platform,
      snoozeAlarmUseCase: SnoozeAlarmUseCase(platform),
      startRelentlessRingingUseCase: StartRelentlessRingingUseCase(platform),
      emergencyOverrideUseCase: EmergencyOverrideUseCase(platform),
      completeAlarmUseCase: CompleteAlarmUseCase(platform),
      sessions: sessions,
      activeAlarms: activeAlarms,
    );
  }

  AlarmRingingEvent triggered(AlarmStrictness strictness) =>
      AlarmRingingEvent.alarmTriggered(
        prayer: Prayer.asr,
        scheduledAt: at,
        strictness: strictness,
      );

  setUp(() {
    sessions = FakeRingSessions();
    activeAlarms = FakeActiveAlarms();
  });

  blocTest<AlarmRingingBloc, AlarmRingingState>(
    'a light alarm is shown without ringing or pinning from the app',
    build: build,
    act: (bloc) => bloc.add(triggered(AlarmStrictness.light)),
    verify: (bloc) {
      expect(bloc.state.entity.prayer, Prayer.asr);
      expect(bloc.state.canSnooze, isTrue);
      expect(sessions.calls, isEmpty);
    },
  );

  blocTest<AlarmRingingBloc, AlarmRingingState>(
    'a medium alarm on its third ring cannot be snoozed',
    setUp: () => activeAlarms.active = ActiveOccurrence(
      prayer: Prayer.asr,
      scheduledAt: at,
      strictness: AlarmStrictness.medium,
      state: ActiveAlarmState.ringing,
      ringsUsed: 3,
    ),
    build: build,
    act: (bloc) => bloc.add(triggered(AlarmStrictness.medium)),
    verify: (bloc) => expect(bloc.state.canSnooze, isFalse),
  );

  blocTest<AlarmRingingBloc, AlarmRingingState>(
    'snoozing a medium alarm uses the native session and leaves the screen',
    build: build,
    act: (bloc) async {
      bloc.add(triggered(AlarmStrictness.medium));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const AlarmRingingEvent.snoozeRequested());
    },
    verify: (bloc) {
      expect(sessions.calls, ['snooze asr']);
      expect(bloc.state.isDismissed, isTrue);
    },
  );

  blocTest<AlarmRingingBloc, AlarmRingingState>(
    'Stop on a light alarm stops it natively and leaves the screen',
    build: build,
    act: (bloc) async {
      bloc.add(triggered(AlarmStrictness.light));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const AlarmRingingEvent.stopRequested());
    },
    verify: (bloc) {
      expect(sessions.calls, ['stop asr']);
      expect(bloc.state.isDismissed, isTrue);
    },
  );

  late RecordingPlatform platform;

  blocTest<AlarmRingingBloc, AlarmRingingState>(
    'ending a merged strict alarm from its screen ends every member',
    setUp: () => platform = RecordingPlatform(),
    build: () => build(platform),
    act: (bloc) async {
      bloc.add(
        AlarmRingingEvent.alarmTriggered(
          prayer: Prayer.asr,
          scheduledAt: at,
          merged: [
            DueOccurrence(
              prayer: Prayer.dhuhr,
              scheduledAt: at,
              strictness: AlarmStrictness.light,
            ),
          ],
        ),
      );
      await Future<void>.delayed(Duration.zero);
      bloc.add(const AlarmRingingEvent.challengeSucceeded());
    },
    verify: (_) => expect(platform.ended, [Prayer.dhuhr, Prayer.asr]),
  );
}
