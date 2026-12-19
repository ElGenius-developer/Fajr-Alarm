import 'package:fajr_alarm/features/prayer_schedule/data/models/prayer_alarm_hive_type_ids.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';
import 'package:hive_ce/hive.dart';

/// Hive persistence model for [PrayerCalculationSettings].
class PrayerCalculationSettingsHiveModel {
  const PrayerCalculationSettingsHiveModel({
    required this.latitude,
    required this.longitude,
    required this.cityName,
    required this.methodIndex,
    required this.madhabIndex,
  });

  factory PrayerCalculationSettingsHiveModel.fromDomain(
    PrayerCalculationSettings settings,
  ) {
    return PrayerCalculationSettingsHiveModel(
      latitude: settings.latitude,
      longitude: settings.longitude,
      cityName: settings.cityName ?? '',
      methodIndex: settings.method.index,
      madhabIndex: settings.madhab.index,
    );
  }

  final double latitude;
  final double longitude;
  final String cityName;
  final int methodIndex;
  final int madhabIndex;

  PrayerCalculationSettings toDomain() {
    return PrayerCalculationSettings(
      latitude: latitude,
      longitude: longitude,
      cityName: cityName.isEmpty ? null : cityName,
      method:
          FajrCalculationMethod.values[methodIndex.clamp(
            0,
            FajrCalculationMethod.values.length - 1,
          )],
      madhab:
          FajrMadhab.values[madhabIndex.clamp(0, FajrMadhab.values.length - 1)],
    );
  }
}

/// Explicit [TypeAdapter] for [PrayerCalculationSettingsHiveModel].
class PrayerCalculationSettingsHiveAdapter
    extends TypeAdapter<PrayerCalculationSettingsHiveModel> {
  const PrayerCalculationSettingsHiveAdapter();

  @override
  int get typeId => PrayerAlarmHiveTypeIds.calculationSettings;

  @override
  PrayerCalculationSettingsHiveModel read(BinaryReader reader) {
    final latitude = reader.readDouble();
    final longitude = reader.readDouble();
    final cityName = reader.readString();
    final methodIndex = reader.readInt();
    final madhabIndex = reader.readInt();
    return PrayerCalculationSettingsHiveModel(
      latitude: latitude,
      longitude: longitude,
      cityName: cityName,
      methodIndex: methodIndex,
      madhabIndex: madhabIndex,
    );
  }

  @override
  void write(BinaryWriter writer, PrayerCalculationSettingsHiveModel obj) {
    writer
      ..writeDouble(obj.latitude)
      ..writeDouble(obj.longitude)
      ..writeString(obj.cityName)
      ..writeInt(obj.methodIndex)
      ..writeInt(obj.madhabIndex);
  }
}
