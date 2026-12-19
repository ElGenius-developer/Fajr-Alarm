/// Hive typeIds owned by the prayer_schedule feature.
///
/// Already taken elsewhere: 10, 11, 12, 13 (settings_and_streak) and 30
/// (onboarding). 20 (v1.0 schedule cache) and 21 (v1.0 Fajr config) are
/// reserved and must never be reused: 21 is still read to migrate v1.0 data.
abstract final class PrayerAlarmHiveTypeIds {
  static const int legacyScheduleCache = 20;
  static const int legacyFajrConfig = 21;
  static const int calculationSettings = 40;
  static const int prayerAlarm = 41;
  static const int scheduleDay = 42;
}
