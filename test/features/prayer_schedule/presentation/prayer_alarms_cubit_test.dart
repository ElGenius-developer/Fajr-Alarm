import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_edits.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/user_settings.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/vacation_mode_config.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/alarms_harness.dart';

void main() {
  late AlarmsHarness harness;
  late PrayerAlarmsCubit cubit;

  setUp(() {
    harness = AlarmsHarness();
    cubit = harness.cubit();
  });

  PrayerAlarm asrBefore(int minutes) => cubit.state
      .alarmOf(Prayer.asr)
      .withLegacyTiming(
        AlarmTiming.relative(
          direction: AdhanOffsetDirection.before,
          minutes: minutes,
        ),
      );

  test('quick successive edits are saved once, with the last value', () async {
    await cubit.load();

    cubit.edit(asrBefore(5));
    cubit.edit(asrBefore(10));
    cubit.edit(asrBefore(15));
    expect(harness.alarms.saved, isEmpty);

    await Future<void>.delayed(cubit.saveDelay);
    await cubit.flush();

    expect(harness.alarms.saved, hasLength(1));
    expect(
      harness.alarms.alarms[Prayer.asr]!.timing,
      const AlarmTiming.relative(
        direction: AdhanOffsetDirection.before,
        minutes: 15,
      ),
    );
    expect(cubit.state.pending, isEmpty);
  });

  test('closing right after an edit still saves it', () async {
    await cubit.load();

    cubit.edit(asrBefore(20));
    await cubit.close();

    expect(harness.alarms.saved, hasLength(1));
  });

  test('a failed save restores the stored alarm and reports it', () async {
    await cubit.load();
    harness.alarms.saveFailure = const Failure.cache(message: 'disk full');

    await cubit.setEnabled(Prayer.asr, isEnabled: true);

    expect(cubit.state.alarmOf(Prayer.asr).isEnabled, isFalse);
    expect(cubit.state.actionFailure, isA<CacheFailure>());
  });

  test('first switching Asr on gives a light alarm at the adhan', () async {
    await cubit.load();

    await cubit.setEnabled(Prayer.asr, isEnabled: true);

    final PrayerAlarm stored = harness.alarms.alarms[Prayer.asr]!;
    expect(stored.isEnabled, isTrue);
    expect(stored.timing, AlarmTiming.atAdhan);
    expect(stored.strictness, AlarmStrictness.light);
  });

  test('the Pre-Fajr lock refuses a Fajr change and allows Asr', () async {
    harness.now = DateTime(2026, 5, 2, 1);
    await cubit.load();
    harness.now = harness.schedule.nextAlarm!.subtract(
      const Duration(minutes: 10),
    );
    await cubit.load();

    await cubit.setEnabled(Prayer.fajr, isEnabled: false);

    expect(cubit.state.actionFailure, isA<LockWindowFailure>());
    expect(cubit.state.alarmOf(Prayer.fajr).isEnabled, isTrue);

    await cubit.setEnabled(Prayer.asr, isEnabled: true);

    expect(cubit.state.actionFailure, isNull);
    expect(harness.alarms.alarms[Prayer.asr]!.isEnabled, isTrue);
  });

  test('during a long vacation the next alarm is after it ends', () async {
    harness.settings.settings = UserSettings(
      vacationMode: VacationModeConfig(
        startDate: harness.now,
        durationDays: 20,
        endDate: harness.now.add(const Duration(days: 20)),
      ),
    );

    await cubit.load();

    final next = cubit.nextAlarm!.scheduledAt;
    expect(next.isAfter(harness.now.add(const Duration(days: 20))), isTrue);
  });

  test('a fixed time and back keeps the old Fajr offset', () async {
    const AlarmTiming old = AlarmTiming.relative(
      direction: AdhanOffsetDirection.before,
      minutes: 90,
    );
    harness.alarms.alarms[Prayer.fajr] = PrayerAlarm.defaultFor(Prayer.fajr)
        .withLegacyTiming(old);
    harness.now = DateTime(2026, 5, 2, 12);
    await cubit.load();

    cubit.useFixedTime(Prayer.fajr, hour: 3, minute: 30);
    expect(
      cubit.state.alarmOf(Prayer.fajr).timing,
      const AlarmTiming.fixed(hour: 3, minute: 30),
    );
    cubit.useAdhanTiming(Prayer.fajr);

    expect(cubit.state.alarmOf(Prayer.fajr).timing, old);
    await cubit.flush();
    expect(harness.alarms.saved, isEmpty);
  });

  test('leaving a stored fixed time returns to the adhan', () async {
    harness.alarms.alarms[Prayer.asr] = PrayerAlarm.defaultFor(Prayer.asr)
        .withLegacyTiming(const AlarmTiming.fixed(hour: 16, minute: 0));
    await cubit.load();

    cubit.useAdhanTiming(Prayer.asr);
    await cubit.flush();

    expect(harness.alarms.alarms[Prayer.asr]!.timing, AlarmTiming.atAdhan);
  });

  test('a change the alarm rules refuse is reported, not saved', () async {
    await cubit.load();

    cubit.setStrictness(Prayer.fajr, AlarmStrictness.light);
    await cubit.flush();

    expect(cubit.state.actionFailure, isA<ValidationFailure>());
    expect(harness.alarms.saved, isEmpty);
  });

  test('a migration problem found on load is reported', () async {
    harness.alarms.pendingMigrationFailure = const Failure.cache(
      message: 'bad v1.0 data',
    );

    await cubit.load();

    expect(cubit.state.actionFailure, isA<CacheFailure>());
    expect(cubit.state.alarms, hasLength(6));
  });
}
