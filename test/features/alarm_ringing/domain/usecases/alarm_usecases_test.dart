import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_state_entity.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_status.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/complete_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/emergency_override_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/snooze_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/start_relentless_ringing_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class MockAlarmPlatformRepository extends Mock
    implements AlarmPlatformRepository {}

void main() {
  late MockAlarmPlatformRepository mockRepo;
  late SnoozeAlarmUseCase snoozeUseCase;
  late StartRelentlessRingingUseCase relentlessUseCase;
  late EmergencyOverrideUseCase emergencyUseCase;
  late CompleteAlarmUseCase completeUseCase;

  final snoozedAt = DateTime(2026, 1, 1, 5, 0);

  setUpAll(() {
    registerFallbackValue(DateTime(0));
    registerFallbackValue(Prayer.fajr);
    registerFallbackValue(AlarmStrictness.strict);
  });

  setUp(() {
    mockRepo = MockAlarmPlatformRepository();
    snoozeUseCase = SnoozeAlarmUseCase(mockRepo, now: () => snoozedAt);
    relentlessUseCase = StartRelentlessRingingUseCase(mockRepo);
    emergencyUseCase = EmergencyOverrideUseCase(mockRepo);
    completeUseCase = CompleteAlarmUseCase(mockRepo);

    when(() => mockRepo.stopRinging()).thenAnswer((_) async => right(unit));
    when(
      () => mockRepo.startRinging(
        isDryRun: any(named: 'isDryRun'),
        prayer: any(named: 'prayer'),
        scheduledAt: any(named: 'scheduledAt'),
        strictness: any(named: 'strictness'),
      ),
    ).thenAnswer((_) async => right(unit));
    when(() => mockRepo.muteRingingAudio())
        .thenAnswer((_) async => right(unit));
    when(() => mockRepo.unmuteRingingAudio())
        .thenAnswer((_) async => right(unit));
    when(() => mockRepo.enableScreenPinning())
        .thenAnswer((_) async => right(unit));
    when(() => mockRepo.disableScreenPinning())
        .thenAnswer((_) async => right(unit));
    when(
      () => mockRepo.endActiveAlarm(
        prayer: any(named: 'prayer'),
        scheduledAt: any(named: 'scheduledAt'),
        isDryRun: any(named: 'isDryRun'),
      ),
    ).thenAnswer((_) async => right(unit));
    when(
      () => mockRepo.scheduleSnoozeAlarm(
        at: any(named: 'at'),
        isDryRun: any(named: 'isDryRun'),
        prayer: any(named: 'prayer'),
        occurrenceAt: any(named: 'occurrenceAt'),
        strictness: any(named: 'strictness'),
      ),
    ).thenAnswer((_) async => right(unit));
  });

  group('SnoozeAlarmUseCase', () {
    test(
      'transitions from ringingInitial to snoozed5Min and stops ringing',
      () async {
        const initial = AlarmStateEntity(status: AlarmStatus.ringingInitial);

        final result = await snoozeUseCase(initial);

        expect(
          result,
          right<Failure, AlarmStateEntity>(
            initial.copyWith(status: AlarmStatus.snoozed5Min, snoozeUsed: true),
          ),
        );
        verify(() => mockRepo.stopRinging()).called(1);
      },
    );

    test('arms a native alarm 5 minutes out so ringing resumes if the app is killed', () async {
      const initial = AlarmStateEntity(
        status: AlarmStatus.ringingInitial,
        isDryRun: true,
      );

      await snoozeUseCase(initial);

      verify(
        () => mockRepo.scheduleSnoozeAlarm(
          at: snoozedAt.add(const Duration(minutes: 5)),
          isDryRun: true,
          prayer: Prayer.fajr,
          occurrenceAt: null,
          strictness: AlarmStrictness.strict,
        ),
      ).called(1);
    });

    test(
      'keeps ringing when the native snooze alarm cannot be armed',
      () async {
        when(
          () => mockRepo.scheduleSnoozeAlarm(
            at: any(named: 'at'),
            isDryRun: any(named: 'isDryRun'),
            prayer: any(named: 'prayer'),
            occurrenceAt: any(named: 'occurrenceAt'),
            strictness: any(named: 'strictness'),
          ),
        ).thenAnswer(
          (_) async =>
              left(const Failure.platform(message: 'exact alarm denied')),
        );
        const initial = AlarmStateEntity(status: AlarmStatus.ringingInitial);

        final result = await snoozeUseCase(initial);

        expect(result.isLeft(), isTrue);
        verifyNever(() => mockRepo.stopRinging());
      },
    );

    test('returns ValidationFailure when snooze already used', () async {
      const state = AlarmStateEntity(
        status: AlarmStatus.ringingInitial,
        snoozeUsed: true,
      );

      final result = await snoozeUseCase(state);

      expect(result.isLeft(), isTrue);
      result.fold(
        (failure) => expect(failure, isA<ValidationFailure>()),
        (_) => fail('Expected Left'),
      );
      verifyNever(() => mockRepo.stopRinging());
    });

    test('returns ValidationFailure when not in ringingInitial', () async {
      const state = AlarmStateEntity(status: AlarmStatus.ringingRelentless);

      final result = await snoozeUseCase(state);

      expect(result.isLeft(), isTrue);
      verifyNever(() => mockRepo.stopRinging());
    });
  });

  group('StartRelentlessRingingUseCase', () {
    test(
      'starts ringing, enables screen pinning, increments cycle count',
      () async {
        const state = AlarmStateEntity(
          status: AlarmStatus.snoozed5Min,
          snoozeUsed: true,
        );

        final result = await relentlessUseCase(state);

        expect(
          result,
          right<Failure, AlarmStateEntity>(
            state.copyWith(
              status: AlarmStatus.ringingRelentless,
              relentlessCycleCount: 1,
            ),
          ),
        );
        verify(() => mockRepo.startRinging(isDryRun: false)).called(1);
        verify(() => mockRepo.enableScreenPinning()).called(1);
      },
    );

    test('propagates PlatformFailure when startRinging fails', () async {
      when(() => mockRepo.startRinging(isDryRun: any(named: 'isDryRun')))
          .thenAnswer((_) async => left(const PlatformFailure(message: 'err')));

      const state = AlarmStateEntity(status: AlarmStatus.snoozed5Min);
      final result = await relentlessUseCase(state);

      expect(result.isLeft(), isTrue);
      verifyNever(() => mockRepo.enableScreenPinning());
    });
  });

  group('EmergencyOverrideUseCase', () {
    test('beginTouchMute calls muteRingingAudio when quota > 0', () async {
      final result = await emergencyUseCase.beginTouchMute(
        remainingEmergencyOverrides: 2,
      );

      expect(result, right<Failure, Unit>(unit));
      verify(() => mockRepo.muteRingingAudio()).called(1);
    });

    test(
      'beginTouchMute returns QuotaExceededFailure when quota == 0',
      () async {
        final result = await emergencyUseCase.beginTouchMute(
          remainingEmergencyOverrides: 0,
        );

        result.fold(
          (failure) => expect(failure, isA<QuotaExceededFailure>()),
          (_) => fail('Expected QuotaExceededFailure'),
        );
        verifyNever(() => mockRepo.muteRingingAudio());
      },
    );

    test('cancelEarlyRelease calls unmuteRingingAudio', () async {
      final result = await emergencyUseCase.cancelEarlyRelease();

      expect(result, right<Failure, Unit>(unit));
      verify(() => mockRepo.unmuteRingingAudio()).called(1);
    });

    test('completeOverride stops ringing, disables pinning, cancels alarms, and decrements quota', () async {
      const state = AlarmStateEntity(
        status: AlarmStatus.ringingRelentless,
        remainingEmergencyOverrides: 3,
      );

      final result = await emergencyUseCase.completeOverride(state);

      expect(
        result,
        right<Failure, AlarmStateEntity>(
          state.copyWith(
            status: AlarmStatus.completed,
            remainingEmergencyOverrides: 2,
          ),
        ),
      );
      verify(() => mockRepo.stopRinging()).called(1);
      verify(() => mockRepo.disableScreenPinning()).called(1);
      verify(
        () => mockRepo.endActiveAlarm(
          prayer: Prayer.fajr,
          scheduledAt: null,
          isDryRun: false,
        ),
      ).called(1);
    });

    test('completeOverride does not decrement quota in dry-run mode', () async {
      const state = AlarmStateEntity(
        status: AlarmStatus.ringingInitial,
        isDryRun: true,
        remainingEmergencyOverrides: 3,
      );

      final result = await emergencyUseCase.completeOverride(state);

      expect(
        result,
        right<Failure, AlarmStateEntity>(
          state.copyWith(
            status: AlarmStatus.completed,
            remainingEmergencyOverrides: 3,
          ),
        ),
      );
    });
  });

  group('CompleteAlarmUseCase', () {
    test('stops ringing, disables pinning, cancels alarms, transitions to completed', () async {
      const state = AlarmStateEntity(status: AlarmStatus.challengeActive);

      final result = await completeUseCase(state);

      expect(
        result,
        right<Failure, AlarmStateEntity>(
          state.copyWith(status: AlarmStatus.completed),
        ),
      );
      verify(() => mockRepo.stopRinging()).called(1);
      verify(() => mockRepo.disableScreenPinning()).called(1);
      verify(
        () => mockRepo.endActiveAlarm(
          prayer: Prayer.fajr,
          scheduledAt: null,
          isDryRun: false,
        ),
      ).called(1);
    });

    test(
      'completing Dhuhr ends only Dhuhr and never resets all alarms',
      () async {
        final ringing = DateTime(2026, 5, 6, 12);
        final state = AlarmStateEntity(
          status: AlarmStatus.challengeActive,
          prayer: Prayer.dhuhr,
          scheduledAt: ringing,
        );

        await completeUseCase(state);

        verify(
          () => mockRepo.endActiveAlarm(
            prayer: Prayer.dhuhr,
            scheduledAt: ringing,
            isDryRun: false,
          ),
        ).called(1);
        verifyNever(() => mockRepo.cancelAllAlarms());
      },
    );

    test(
      'overriding an Asr alarm ends only Asr and never resets all alarms',
      () async {
        final ringing = DateTime(2026, 5, 6, 15, 20);
        final state = AlarmStateEntity(
          status: AlarmStatus.ringingRelentless,
          prayer: Prayer.asr,
          scheduledAt: ringing,
        );

        await emergencyUseCase.completeOverride(state);

        verify(
          () => mockRepo.endActiveAlarm(
            prayer: Prayer.asr,
            scheduledAt: ringing,
            isDryRun: false,
          ),
        ).called(1);
        verifyNever(() => mockRepo.cancelAllAlarms());
      },
    );
  });
}
