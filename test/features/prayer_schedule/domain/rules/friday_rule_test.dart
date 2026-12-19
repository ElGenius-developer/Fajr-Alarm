import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/rules/friday_rule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final friday = DateTime(2026, 5, 1);
  final saturday = DateTime(2026, 5, 2);

  test('Dhuhr stays silent on a Friday when Jumuah is enabled', () {
    expect(
      alarmRingsOn(prayer: Prayer.dhuhr, date: friday, isJumuahEnabled: true),
      isFalse,
    );
  });

  test('Dhuhr still rings on a Friday when Jumuah is off', () {
    expect(
      alarmRingsOn(prayer: Prayer.dhuhr, date: friday, isJumuahEnabled: false),
      isTrue,
    );
  });

  test('Dhuhr rings on other days even when Jumuah is enabled', () {
    expect(
      alarmRingsOn(prayer: Prayer.dhuhr, date: saturday, isJumuahEnabled: true),
      isTrue,
    );
  });

  test('Jumuah rings only on Fridays', () {
    expect(
      alarmRingsOn(prayer: Prayer.jumuah, date: friday, isJumuahEnabled: true),
      isTrue,
    );
    expect(
      alarmRingsOn(
        prayer: Prayer.jumuah,
        date: saturday,
        isJumuahEnabled: true,
      ),
      isFalse,
    );
  });

  test('the other prayers ring on a Friday regardless of Jumuah', () {
    for (final prayer in [
      Prayer.fajr,
      Prayer.asr,
      Prayer.maghrib,
      Prayer.isha,
    ]) {
      expect(
        alarmRingsOn(prayer: prayer, date: friday, isJumuahEnabled: true),
        isTrue,
        reason: prayer.name,
      );
    }
  });
}
