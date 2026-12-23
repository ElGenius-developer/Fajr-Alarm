import 'dart:developer' as developer;

import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/prayer_result.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:hive_ce/hive.dart';

abstract final class PrayerResultHive {
  static const int typeId = 14;
  static const String boxName = 'prayer_result_box';
}

/// The stored fields, kept unvalidated: Hive decodes the whole box when it
/// opens, so a bad entry must not throw while being read.
final class PrayerResultRecord {
  const PrayerResultRecord(this.fields);

  factory PrayerResultRecord.fromEntity(PrayerResult result) =>
      PrayerResultRecord(<String, Object?>{
        'prayer': result.prayer.name,
        'scheduledAt': result.scheduledAt.millisecondsSinceEpoch,
        'strictness': result.strictness?.name,
        'outcome': result.outcome?.name,
        'recordedAt': result.recordedAt?.millisecondsSinceEpoch,
        'method': result.method?.name,
      });

  final Map<Object?, Object?> fields;

  /// Null when the stored fields do not describe a result.
  PrayerResult? toEntity() {
    final prayer = Prayer.values.asNameMap()[fields['prayer']];
    final scheduledAt = fields['scheduledAt'];
    final strictnessName = fields['strictness'];
    final strictness = AlarmStrictness.values.asNameMap()[strictnessName];
    final outcomeName = fields['outcome'];
    final outcome = AlarmOutcome.values.asNameMap()[outcomeName];
    final recordedAt = fields['recordedAt'];
    if (prayer == null ||
        scheduledAt is! int ||
        (strictnessName != null && strictness == null) ||
        (outcomeName != null && outcome == null) ||
        (recordedAt != null && recordedAt is! int)) {
      return null;
    }
    return PrayerResult(
      prayer: prayer,
      scheduledAt: DateTime.fromMillisecondsSinceEpoch(scheduledAt),
      strictness: strictness,
      outcome: outcome,
      recordedAt: recordedAt is int
          ? DateTime.fromMillisecondsSinceEpoch(recordedAt)
          : null,
      method: CompletionMethod.values.asNameMap()[fields['method']],
    );
  }
}

class PrayerResultRecordAdapter extends TypeAdapter<PrayerResultRecord> {
  @override
  final int typeId = PrayerResultHive.typeId;

  @override
  PrayerResultRecord read(BinaryReader reader) =>
      PrayerResultRecord(reader.readMap());

  @override
  void write(BinaryWriter writer, PrayerResultRecord obj) =>
      writer.writeMap(obj.fields);
}

void registerPrayerResultAdapter(HiveInterface hive) {
  if (!hive.isAdapterRegistered(PrayerResultHive.typeId)) {
    hive.registerAdapter<PrayerResultRecord>(PrayerResultRecordAdapter());
  }
}

class HivePrayerResultLocalDataSource {
  HivePrayerResultLocalDataSource({
    required this._box,
    void Function(String key)? onCorruptEntry,
  }) : _onCorruptEntry = onCorruptEntry ?? _logCorruptEntry;

  final Box<PrayerResultRecord> _box;
  final void Function(String key) _onCorruptEntry;

  static void _logCorruptEntry(String key) => developer.log(
    'Skipped a corrupt prayer result: $key',
    name: 'prayer_history',
  );

  List<PrayerResult> getAll() => List.unmodifiable(<PrayerResult>[
    for (final key in _box.keys) ?_read('$key'),
  ]);

  // No await before put: Hive updates its in-memory entry synchronously, which
  // keeps this read-then-write from interleaving with another one.
  Future<void> update(
    String key,
    PrayerResult Function(PrayerResult? current) change,
  ) {
    final current = _read(key);
    final next = change(current);
    if (next == current) {
      return Future<void>.value();
    }
    return _box.put(key, PrayerResultRecord.fromEntity(next));
  }

  Future<void> removeWhere(bool Function(PrayerResult result) test) {
    final keys = <Object?>[
      for (final key in _box.keys)
        if (_read('$key') case final result? when test(result)) key,
    ];
    return keys.isEmpty ? Future<void>.value() : _box.deleteAll(keys);
  }

  Stream<void> get changes => _box.watch().map((_) {});

  PrayerResult? _read(String key) {
    final record = _box.get(key);
    if (record == null) {
      return null;
    }
    final result = record.toEntity();
    if (result == null) {
      _onCorruptEntry(key);
    }
    return result;
  }
}
