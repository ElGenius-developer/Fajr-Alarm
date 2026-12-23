import 'dart:io';

import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/data/datasources/prayer_result_local_data_source.dart';
import 'package:fajr_alarm/features/settings_and_streak/data/repositories/prayer_result_repository_impl.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/prayer_result.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/get_other_prayer_summaries_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_alarm_outcome_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/cubit/other_prayers_stats_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  late Directory directory;
  late Box<PrayerResultRecord> box;
  late List<String> corrupt;
  late PrayerResultRepositoryImpl repository;
  late RecordAlarmOutcomeUseCase recorder;
  final now = DateTime(2026, 12, 23, 18);
  final asr = DateTime(2026, 12, 23, 14, 45);

  Future<void> open() async {
    box = await Hive.openBox<PrayerResultRecord>(PrayerResultHive.boxName);
    repository = PrayerResultRepositoryImpl(
      HivePrayerResultLocalDataSource(box: box, onCorruptEntry: corrupt.add),
    );
    recorder = RecordAlarmOutcomeUseCase(results: repository, now: () => now);
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('prayer_results');
    Hive.init(directory.path);
    registerPrayerResultAdapter(Hive);
    corrupt = [];
    await open();
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> record(
    AlarmOutcome outcome, {
    Prayer prayer = Prayer.asr,
    DateTime? scheduledAt,
  }) async {
    final result = await recorder.record(
      prayer: prayer,
      scheduledAt: scheduledAt ?? asr,
      outcome: outcome,
      at: now,
    );
    expect(result.isRight(), isTrue);
  }

  Future<List<PrayerResult>> stored() async =>
      (await repository.getAll()).getOrElse((f) => fail(f.message));

  test('a recorded result survives reopening the box', () async {
    await record(AlarmOutcome.overridden);
    await box.close();
    await open();

    expect(await stored(), [
      PrayerResult(
        prayer: Prayer.asr,
        scheduledAt: asr,
        outcome: AlarmOutcome.overridden,
        recordedAt: now,
      ),
    ]);
  });

  test('recording the same occurrence twice keeps one entry', () async {
    await record(AlarmOutcome.completed);
    await record(AlarmOutcome.completed);

    expect(await stored(), hasLength(1));
  });

  test('a completion is not downgraded to missed', () async {
    await record(AlarmOutcome.completed);
    await record(AlarmOutcome.missed);

    expect((await stored()).single.outcome, AlarmOutcome.completed);
  });

  test('a late completion replaces a miss', () async {
    await record(AlarmOutcome.missed);
    await record(AlarmOutcome.completed);

    expect((await stored()).single.outcome, AlarmOutcome.completed);
  });

  test('concurrent reports of one occurrence keep the stronger one', () async {
    await Future.wait([
      record(AlarmOutcome.completed),
      record(AlarmOutcome.missed),
    ]);

    expect((await stored()).single.outcome, AlarmOutcome.completed);
  });

  test('two occurrences on one calendar day are both kept', () async {
    await record(
      AlarmOutcome.completed,
      prayer: Prayer.isha,
      scheduledAt: DateTime(2026, 12, 22, 0, 30),
    );
    await record(
      AlarmOutcome.completed,
      prayer: Prayer.isha,
      scheduledAt: DateTime(2026, 12, 22, 19),
    );

    expect(await stored(), hasLength(2));
  });

  test('a Fajr result is not stored with the other prayers', () async {
    await record(AlarmOutcome.completed, prayer: Prayer.fajr);

    expect(await stored(), isEmpty);
  });

  test('only the last 30 calendar days are kept', () async {
    final oldestKept = DateTime(2026, 11, 24, 0, 1);
    await record(
      AlarmOutcome.completed,
      scheduledAt: DateTime(2026, 11, 23, 23, 59),
    );
    await record(AlarmOutcome.completed, scheduledAt: oldestKept);

    expect((await stored()).map((r) => r.scheduledAt), [oldestKept]);
  });

  test('the card totals update when a result is recorded', () async {
    final cubit = OtherPrayersStatsCubit(
      GetOtherPrayerSummariesUseCase(results: repository, now: () => now),
    );
    addTearDown(cubit.close);
    await cubit.load();
    final updated = cubit.stream.first;

    await record(AlarmOutcome.completed);

    expect(
      await updated,
      isA<OtherPrayersStatsLoaded>().having((s) => s.summaries, 'summaries', [
        const PrayerHistorySummary(prayer: Prayer.asr, completed: 1, total: 1),
      ]),
    );
  });

  test('a corrupt entry is skipped and reported', () async {
    await box.put(
      'broken',
      const PrayerResultRecord({'prayer': 'asr', 'scheduledAt': 'noon'}),
    );
    await record(AlarmOutcome.completed);
    await box.close();
    await open();

    expect(await stored(), hasLength(1));
    expect(corrupt, contains('broken'));
  });

  test('the completion method survives reopening the box', () async {
    await recorder.record(
      prayer: Prayer.asr,
      scheduledAt: asr,
      outcome: AlarmOutcome.completed,
      at: now,
      method: CompletionMethod.light,
    );
    await box.close();
    await open();

    expect((await stored()).single.method, CompletionMethod.light);
  });

  test('a result stored before methods were added still loads', () async {
    await box.put(
      'old',
      PrayerResultRecord(<String, Object?>{
        'prayer': 'asr',
        'scheduledAt': asr.millisecondsSinceEpoch,
        'strictness': 'medium',
        'outcome': 'completed',
        'recordedAt': now.millisecondsSinceEpoch,
      }),
    );
    await box.close();
    await open();

    final result = (await stored()).single;
    expect((result.outcome, result.method), (AlarmOutcome.completed, null));
  });
}
