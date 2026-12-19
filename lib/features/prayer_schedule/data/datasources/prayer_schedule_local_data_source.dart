import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_alarm_hive_type_ids.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_schedule_day_hive_model.dart';
import 'package:hive_ce/hive.dart';

/// Local persistence contract for the 30-day rolling schedule cache and the
/// next scheduled alarm time.
abstract interface class PrayerScheduleLocalDataSource {
  Future<List<PrayerScheduleDayHiveModel>> get30DaySchedule();
  Future<void> save30DaySchedule(List<PrayerScheduleDayHiveModel> schedules);
  Future<DateTime?> getNextScheduledAlarm();
  Future<void> saveNextScheduledAlarm(DateTime? alarmTime);
}

/// `hive_ce` implementation using explicit [TypeAdapter]s and strongly-typed boxes.
class PrayerScheduleLocalDataSourceImpl
    implements PrayerScheduleLocalDataSource {
  PrayerScheduleLocalDataSourceImpl(this._hive);

  /// The v1.0 cache box `prayer_schedule_30d_box` is deliberately left
  /// unopened: it is only a cache and is recomputed into this one.
  static const String scheduleBoxName = 'prayer_schedule_days_box';
  static const String metaBoxName = 'prayer_schedule_meta_box';

  static const String _nextAlarmKey = 'next_scheduled_alarm_ms';

  final HiveInterface _hive;

  void _ensureAdaptersRegistered() {
    if (!_hive.isAdapterRegistered(PrayerAlarmHiveTypeIds.scheduleDay)) {
      _hive.registerAdapter(const PrayerScheduleDayHiveAdapter());
    }
  }

  Future<Box<PrayerScheduleDayHiveModel>> _openScheduleBox() async {
    _ensureAdaptersRegistered();
    if (_hive.isBoxOpen(scheduleBoxName)) {
      return _hive.box<PrayerScheduleDayHiveModel>(scheduleBoxName);
    }
    return _hive.openBox<PrayerScheduleDayHiveModel>(scheduleBoxName);
  }

  Future<Box<int>> _openMetaBox() async {
    if (_hive.isBoxOpen(metaBoxName)) {
      return _hive.box<int>(metaBoxName);
    }
    return _hive.openBox<int>(metaBoxName);
  }

  @override
  Future<List<PrayerScheduleDayHiveModel>> get30DaySchedule() async {
    final box = await _openScheduleBox();
    final items = box.values.toList(growable: false)
      ..sort((a, b) => a.dateMillis.compareTo(b.dateMillis));
    return items;
  }

  @override
  Future<void> save30DaySchedule(
    List<PrayerScheduleDayHiveModel> schedules,
  ) async {
    final box = await _openScheduleBox();
    await box.clear();
    final entries = <String, PrayerScheduleDayHiveModel>{};
    for (var i = 0; i < schedules.length; i++) {
      entries['day_$i'] = schedules[i];
    }
    await box.putAll(entries);
  }

  @override
  Future<DateTime?> getNextScheduledAlarm() async {
    final box = await _openMetaBox();
    final millis = box.get(_nextAlarmKey);
    if (millis == null) {
      return null;
    }
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  @override
  Future<void> saveNextScheduledAlarm(DateTime? alarmTime) async {
    final box = await _openMetaBox();
    if (alarmTime == null) {
      await box.delete(_nextAlarmKey);
      return;
    }
    await box.put(_nextAlarmKey, alarmTime.millisecondsSinceEpoch);
  }
}
