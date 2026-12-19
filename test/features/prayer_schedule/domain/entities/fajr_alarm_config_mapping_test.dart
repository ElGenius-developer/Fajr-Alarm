import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config_mapping.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const relative = FajrAlarmConfig(
    latitude: 21.4225,
    longitude: 39.8262,
    cityName: 'Makkah',
    calculationMethod: FajrCalculationMethod.ummAlQura,
    madhab: FajrMadhab.hanafi,
    offsetDirection: FajrOffsetDirection.before,
    offsetMinutes: 20,
    isEnabled: false,
  );

  test('a relative Fajr config round-trips through settings and alarm', () {
    final back = fajrConfigFrom(
      relative.toCalculationSettings(),
      relative.toFajrAlarm(),
    );

    expect(back, relative);
  });

  test('a manual-time Fajr config keeps its fixed hour and minute', () {
    const manual = FajrAlarmConfig(
      latitude: 30.0444,
      longitude: 31.2357,
      mode: FajrAlarmMode.manualTime,
      manualHour: 3,
      manualMinute: 45,
    );

    final alarm = manual.toFajrAlarm();

    expect(alarm.timing, const AlarmTiming.fixed(hour: 3, minute: 45));
    expect(
      fajrConfigFrom(manual.toCalculationSettings(), alarm).manualMinute,
      45,
    );
  });

  test('an old offset outside 5 to 60 minutes is carried over unchanged', () {
    final alarm = relative
        .copyWith(offsetDirection: FajrOffsetDirection.after, offsetMinutes: 90)
        .toFajrAlarm();

    expect(
      alarm.timing,
      const AlarmTiming.relative(
        direction: AdhanOffsetDirection.after,
        minutes: 90,
      ),
    );
  });

  test('at the adhan carries no offset minutes', () {
    final alarm = relative
        .copyWith(offsetDirection: FajrOffsetDirection.at, offsetMinutes: 15)
        .toFajrAlarm();

    expect(alarm.timing, AlarmTiming.atAdhan);
  });

  test('saving the config keeps a challenge picked earlier', () {
    final barcode = PrayerAlarm.defaultFor(Prayer.fajr)
        .withChallenge(AlarmChallenge.barcode)
        .getOrElse((_) => throw 'invalid');

    final alarm = relative.toFajrAlarm(previous: barcode);

    expect(alarm.challenge, AlarmChallenge.barcode);
    expect(alarm.prayer, Prayer.fajr);
  });
}
