import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/get_next_fajr_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/is_within_pre_fajr_lock_window_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/update_fajr_alarm_config_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/update_prayer_alarm_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../alarm_ringing/support/session_fakes.dart';
import '../../support/fake_prayer_alarm_repository.dart';
import '../../support/fake_prayer_schedule_repository.dart';

void main() {
  late FakePrayerAlarmRepository alarms;
  late FakeActiveAlarms activeAlarms;
  late FakeRingSessions sessions;
  late UpdatePrayerAlarmUseCase update;

  void ringing(Prayer prayer, AlarmStrictness strictness) {
    activeAlarms.active = ActiveOccurrence(
      prayer: prayer,
      scheduledAt: DateTime(2026, 5, 6, 15, 20),
      strictness: strictness,
      state: ActiveAlarmState.snoozed,
    );
  }

  setUp(() {
    alarms = FakePrayerAlarmRepository();
    activeAlarms = FakeActiveAlarms();
    sessions = FakeRingSessions();
    final schedule = FakePrayerScheduleRepository();
    update = UpdatePrayerAlarmUseCase(
      alarms: alarms,
      updateFajr: UpdateFajrAlarmConfigUseCase(
        repository: schedule,
        calculate30DaySchedule: Calculate30DayScheduleUseCase(schedule),
        getNextFajrAlarm: const GetNextFajrAlarmUseCase(),
        isWithinLockWindow: const IsWithinPreFajrLockWindowUseCase(),
        activeAlarms: activeAlarms,
      ),
      activeAlarms: activeAlarms,
      sessions: sessions,
    );
  });

  PrayerAlarm off(Prayer prayer) =>
      PrayerAlarm.defaultFor(prayer).withEnabled(isEnabled: false);

  for (final strictness in [AlarmStrictness.strict, AlarmStrictness.medium]) {
    test('a snoozed ${strictness.name} alarm cannot be turned off', () async {
      ringing(Prayer.asr, strictness);

      final result = await update(alarm: off(Prayer.asr));

      expect(
        result.swap().getOrElse((_) => throw StateError('saved')),
        isA<AlarmActiveFailure>(),
      );
    });
  }

  test('a ringing Fajr cannot be edited', () async {
    ringing(Prayer.fajr, AlarmStrictness.strict);

    final result = await update(alarm: off(Prayer.fajr));

    expect(result.isLeft(), isTrue);
  });

  test('a second active alarm does not unlock a snoozed Fajr', () async {
    ringing(Prayer.asr, AlarmStrictness.light);
    activeAlarms.others = [
      ActiveOccurrence(
        prayer: Prayer.fajr,
        scheduledAt: DateTime(2026, 5, 6, 4),
        strictness: AlarmStrictness.strict,
        state: ActiveAlarmState.snoozed,
      ),
    ];

    expect((await update(alarm: off(Prayer.fajr))).isLeft(), isTrue);
  });

  test('another prayer stays editable while one rings', () async {
    ringing(Prayer.asr, AlarmStrictness.strict);

    expect((await update(alarm: off(Prayer.dhuhr))).isRight(), isTrue);
  });

  test('turning a light alarm off while snoozed also ends it', () async {
    ringing(Prayer.asr, AlarmStrictness.light);

    final result = await update(alarm: off(Prayer.asr));

    expect(result.isRight(), isTrue);
    expect(sessions.calls, ['stop asr']);
  });
}
