import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_alarm_hive_type_ids.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:hive_ce/hive.dart';

/// Hive persistence model for one day of [PrayerSchedule]. Times are stored
/// as epoch milliseconds.
class PrayerScheduleDayHiveModel {
  const PrayerScheduleDayHiveModel({
    required this.dateMillis,
    required this.fajrMillis,
    required this.sunriseMillis,
    required this.dhuhrMillis,
    required this.asrMillis,
    required this.maghribMillis,
    required this.ishaMillis,
  });

  factory PrayerScheduleDayHiveModel.fromDomain(PrayerSchedule day) {
    return PrayerScheduleDayHiveModel(
      dateMillis: day.date.millisecondsSinceEpoch,
      fajrMillis: day.fajrTime.millisecondsSinceEpoch,
      sunriseMillis: day.sunriseTime.millisecondsSinceEpoch,
      dhuhrMillis: day.dhuhrTime.millisecondsSinceEpoch,
      asrMillis: day.asrTime.millisecondsSinceEpoch,
      maghribMillis: day.maghribTime.millisecondsSinceEpoch,
      ishaMillis: day.ishaTime.millisecondsSinceEpoch,
    );
  }

  final int dateMillis;
  final int fajrMillis;
  final int sunriseMillis;
  final int dhuhrMillis;
  final int asrMillis;
  final int maghribMillis;
  final int ishaMillis;

  PrayerSchedule toDomain() {
    DateTime at(int millis) => DateTime.fromMillisecondsSinceEpoch(millis);
    return PrayerSchedule(
      date: at(dateMillis),
      fajrTime: at(fajrMillis),
      sunriseTime: at(sunriseMillis),
      dhuhrTime: at(dhuhrMillis),
      asrTime: at(asrMillis),
      maghribTime: at(maghribMillis),
      ishaTime: at(ishaMillis),
    );
  }
}

/// Explicit [TypeAdapter] for [PrayerScheduleDayHiveModel].
class PrayerScheduleDayHiveAdapter
    extends TypeAdapter<PrayerScheduleDayHiveModel> {
  const PrayerScheduleDayHiveAdapter();

  @override
  int get typeId => PrayerAlarmHiveTypeIds.scheduleDay;

  @override
  PrayerScheduleDayHiveModel read(BinaryReader reader) {
    final dateMillis = reader.readInt();
    final fajrMillis = reader.readInt();
    final sunriseMillis = reader.readInt();
    final dhuhrMillis = reader.readInt();
    final asrMillis = reader.readInt();
    final maghribMillis = reader.readInt();
    final ishaMillis = reader.readInt();
    return PrayerScheduleDayHiveModel(
      dateMillis: dateMillis,
      fajrMillis: fajrMillis,
      sunriseMillis: sunriseMillis,
      dhuhrMillis: dhuhrMillis,
      asrMillis: asrMillis,
      maghribMillis: maghribMillis,
      ishaMillis: ishaMillis,
    );
  }

  @override
  void write(BinaryWriter writer, PrayerScheduleDayHiveModel obj) {
    writer
      ..writeInt(obj.dateMillis)
      ..writeInt(obj.fajrMillis)
      ..writeInt(obj.sunriseMillis)
      ..writeInt(obj.dhuhrMillis)
      ..writeInt(obj.asrMillis)
      ..writeInt(obj.maghribMillis)
      ..writeInt(obj.ishaMillis);
  }
}
