import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fixed_time_warning.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/preview_prayer_alarms_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/vacation_mode_config.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fixed_schedules.dart';

void main() {
  const preview = PreviewPrayerAlarmsUseCase();
  // 2026-05-01 is a Friday.
  final DateTime friday = DateTime(2026, 5, 1, 9);
  final schedules = fixedDays(friday);

  PrayerAlarm on(Prayer prayer, [AlarmTiming timing = AlarmTiming.atAdhan]) =>
      PrayerAlarm.defaultFor(prayer)
          .withEnabled(isEnabled: true)
          .withLegacyTiming(timing);

  test('a switched-off alarm still shows when it would ring', () {
    final off = PrayerAlarm.defaultFor(Prayer.asr);

    final result = preview(
      alarm: off,
      alarms: [off],
      schedules: schedules,
      now: friday,
    );

    expect(result.ringAt, DateTime(2026, 5, 1, 15, 30));
    expect(result.adhanAt, DateTime(2026, 5, 1, 15, 30));
  });

  test('Dhuhr skips Friday while Jumuah is on', () {
    final result = preview(
      alarm: on(Prayer.dhuhr),
      alarms: [on(Prayer.dhuhr), on(Prayer.jumuah)],
      schedules: schedules,
      now: friday,
    );

    expect(result.ringAt, DateTime(2026, 5, 2, 12));
  });

  test('a fixed time far before the adhan is flagged', () {
    final asr = on(Prayer.asr, const AlarmTiming.fixed(hour: 9, minute: 30));

    final result = preview(
      alarm: asr,
      alarms: [asr],
      schedules: schedules,
      now: friday,
    );

    expect(result.warning, FixedTimeWarning.moreThanOneHourBeforeAdhan);
    expect(result.ringAt, DateTime(2026, 5, 1, 9, 30));
  });

  test('the next alarm is the earliest one after a vacation ends', () {
    final next = preview.next(
      alarms: [on(Prayer.fajr), on(Prayer.asr)],
      schedules: schedules,
      now: friday,
      vacation: VacationModeConfig(
        startDate: friday,
        durationDays: 2,
        endDate: DateTime(2026, 5, 3, 9),
      ),
    );

    expect(next?.prayer, Prayer.asr);
    expect(next?.scheduledAt, DateTime(2026, 5, 3, 15, 30));
  });

  test('Dhuhr and Jumuah at the same adhan are not reported as close', () {
    final close = preview.closeTo(
      prayer: Prayer.jumuah,
      alarms: [on(Prayer.dhuhr), on(Prayer.jumuah)],
      schedules: schedules,
      now: friday,
    );

    expect(close, isEmpty);
  });

  test('two enabled alarms ten minutes apart are reported', () {
    final asr = on(Prayer.asr, const AlarmTiming.fixed(hour: 17, minute: 50));

    final close = preview.closeTo(
      prayer: Prayer.asr,
      alarms: [asr, on(Prayer.maghrib)],
      schedules: schedules,
      now: friday,
    );

    expect(close, [Prayer.maghrib]);
  });

  test('a switched-off alarm is never close to another', () {
    final asr = PrayerAlarm.defaultFor(Prayer.asr)
        .withLegacyTiming(const AlarmTiming.fixed(hour: 17, minute: 50));

    final close = preview.closeTo(
      prayer: Prayer.asr,
      alarms: [asr, on(Prayer.maghrib)],
      schedules: schedules,
      now: friday,
    );

    expect(close, isEmpty);
  });
}
