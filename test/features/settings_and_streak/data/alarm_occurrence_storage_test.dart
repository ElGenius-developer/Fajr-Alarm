import 'dart:io';

import 'package:fajr_alarm/features/settings_and_streak/data/datasources/alarm_occurrence_local_data_source.dart';
import 'package:fajr_alarm/features/settings_and_streak/data/datasources/settings_local_data_source.dart';
import 'package:fajr_alarm/features/settings_and_streak/data/repositories/alarm_occurrence_repository_impl.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/alarm_occurrence.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/streak_stats.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hive_ledger_test_');
    Hive.init(tempDir.path);
    registerSettingsAdapters(Hive);
    registerAlarmOccurrenceAdapter(Hive);
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  test('ledger entries survive closing and reopening the box', () async {
    final entry = AlarmOccurrence(
      prayerId: fajrPrayerId,
      scheduledAt: DateTime(2026, 11, 14, 5),
      status: OccurrenceStatus.missed,
    );
    var box = await Hive.openBox<AlarmOccurrence>('ledger');
    await AlarmOccurrenceRepositoryImpl(
      HiveAlarmOccurrenceLocalDataSource(box: box),
    ).save(entry);
    await box.close();

    box = await Hive.openBox<AlarmOccurrence>('ledger');
    final loaded = await AlarmOccurrenceRepositoryImpl(
      HiveAlarmOccurrenceLocalDataSource(box: box),
    ).getAll();

    expect(loaded.getOrElse((_) => const []), [entry]);
  });

  test('saving a ledger entry does not disturb stored streak stats', () async {
    final streakBox = await Hive.openBox<StreakStats>('streak');
    const stats = StreakStats(currentStreak: 12, longestStreak: 20);
    await streakBox.put('current_streak', stats);
    final ledgerBox = await Hive.openBox<AlarmOccurrence>('ledger');

    await HiveAlarmOccurrenceLocalDataSource(box: ledgerBox).save(
      AlarmOccurrence(
        prayerId: fajrPrayerId,
        scheduledAt: DateTime(2026, 11, 14, 5),
      ),
    );
    await streakBox.close();
    final reopened = await Hive.openBox<StreakStats>('streak');

    expect(reopened.get('current_streak'), stats);
  });

  test('the completion method survives reopening the box', () async {
    final entry = AlarmOccurrence(
      prayerId: fajrPrayerId,
      scheduledAt: DateTime(2026, 11, 14, 5),
      status: OccurrenceStatus.completed,
      method: CompletionMethod.light,
    );
    var box = await Hive.openBox<AlarmOccurrence>('ledger');
    await box.put(entry.key, entry);
    await box.close();

    box = await Hive.openBox<AlarmOccurrence>('ledger');

    expect(box.values.single, entry);
  });

  test('entries stored before the method was added still load', () async {
    final at = DateTime(2026, 11, 14, 5);
    Hive.resetAdapters();
    Hive.registerAdapter<AlarmOccurrence>(_AdapterWithoutMethod());
    var box = await Hive.openBox<AlarmOccurrence>('ledger');
    for (final (key, day) in [('a', at), ('b', DateTime(2026, 11, 15, 5))]) {
      await box.put(
        key,
        AlarmOccurrence(
          prayerId: fajrPrayerId,
          scheduledAt: day,
          status: OccurrenceStatus.completed,
        ),
      );
    }
    await box.close();
    Hive.resetAdapters();
    registerAlarmOccurrenceAdapter(Hive);

    box = await Hive.openBox<AlarmOccurrence>('ledger');

    expect(box.values.map((e) => (e.status, e.method)), [
      (OccurrenceStatus.completed, null),
      (OccurrenceStatus.completed, null),
    ]);
  });
}

/// The layout the app wrote before completion methods.
class _AdapterWithoutMethod extends AlarmOccurrenceAdapter {
  @override
  void write(BinaryWriter writer, AlarmOccurrence obj) {
    writer
      ..writeString(obj.prayerId)
      ..writeInt(obj.scheduledAt.millisecondsSinceEpoch)
      ..writeInt(obj.status.index);
  }
}
