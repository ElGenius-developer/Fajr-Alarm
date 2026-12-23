import 'package:hive_ce/hive.dart';

import '../../domain/entities/alarm_occurrence.dart';
import '../../domain/entities/completion_method.dart';

/// Ledger entries live in their own box and type id so the layout of
/// [StreakStatsAdapter] (typeId 11, read by field order) is never touched.
abstract final class AlarmOccurrenceHive {
  static const int typeId = 13;
  static const String boxName = 'alarm_occurrence_ledger_box';
}

void registerAlarmOccurrenceAdapter(HiveInterface hive) {
  if (!hive.isAdapterRegistered(AlarmOccurrenceHive.typeId)) {
    hive.registerAdapter<AlarmOccurrence>(AlarmOccurrenceAdapter());
  }
}

class AlarmOccurrenceAdapter extends TypeAdapter<AlarmOccurrence> {
  @override
  final int typeId = AlarmOccurrenceHive.typeId;

  @override
  AlarmOccurrence read(BinaryReader reader) {
    final prayerId = reader.readString();
    final scheduledAt = DateTime.fromMillisecondsSinceEpoch(reader.readInt());
    final statusIndex = reader.readInt();
    // Appended later: entries stored before it end at the status.
    final method = reader.availableBytes > 0
        ? CompletionMethod.values.asNameMap()[reader.readString()]
        : null;
    return AlarmOccurrence(
      prayerId: prayerId,
      scheduledAt: scheduledAt,
      status: OccurrenceStatus.values[statusIndex],
      method: method,
    );
  }

  @override
  void write(BinaryWriter writer, AlarmOccurrence obj) {
    writer
      ..writeString(obj.prayerId)
      ..writeInt(obj.scheduledAt.millisecondsSinceEpoch)
      ..writeInt(obj.status.index);
    if (obj.method case final method?) {
      writer.writeString(method.name);
    }
  }
}

abstract interface class AlarmOccurrenceLocalDataSource {
  Future<List<AlarmOccurrence>> getAll();

  Future<void> save(AlarmOccurrence occurrence);

  Future<void> remove(String key);
}

class HiveAlarmOccurrenceLocalDataSource
    implements AlarmOccurrenceLocalDataSource {
  HiveAlarmOccurrenceLocalDataSource({required this._box});

  final Box<AlarmOccurrence> _box;

  @override
  Future<List<AlarmOccurrence>> getAll() async =>
      List.unmodifiable(_box.values);

  @override
  Future<void> save(AlarmOccurrence occurrence) =>
      _box.put(occurrence.key, occurrence);

  @override
  Future<void> remove(String key) => _box.delete(key);
}
