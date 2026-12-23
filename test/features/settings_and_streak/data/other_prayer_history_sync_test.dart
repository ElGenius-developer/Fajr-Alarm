import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/data/repositories/ledger_alarm_platform_repository.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_scheduled_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/record_scheduled_prayer_results_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_fakes.dart';
import 'ledger_alarm_platform_repository_test.dart' show FakeAlarmPlatform;

void main() {
  late InMemoryAlarmOccurrenceRepository ledger;
  late InMemoryPrayerResultRepository history;
  late LedgerAlarmPlatformRepository repository;
  final fajr = DateTime(2026, 12, 24, 5);
  final asr = DateTime(2026, 12, 24, 14, 45);
  final window = [
    for (final (prayer, at) in [(Prayer.fajr, fajr), (Prayer.asr, asr)])
      PlannedAlarmOccurrence(
        prayer: prayer,
        scheduledAt: at,
        strictness: AlarmStrictness.strict,
      ),
  ];

  setUp(() {
    ledger = InMemoryAlarmOccurrenceRepository();
    history = InMemoryPrayerResultRepository();
    final settings = InMemorySettingsAndStreakRepository();
    repository = LedgerAlarmPlatformRepository(
      inner: FakeAlarmPlatform(),
      recordScheduled: RecordScheduledOccurrencesUseCase(ledger, settings),
      recordOtherPrayers: RecordScheduledPrayerResultsUseCase(
        history,
        settings,
      ),
      now: () => DateTime(2026, 12, 23, 22),
    );
  });

  test(
    'a sync splits Fajr into the ledger and the rest into history',
    () async {
      await repository.syncAlarms(window);

      expect(ledger.all, [fajrAt(fajr)]);
      expect(history.all.map((r) => r.prayer), [Prayer.asr]);
    },
  );

  test('a history failure does not fail the sync', () async {
    history.failure = const Failure.cache(message: 'disk');

    final outcome = await repository.syncAlarms(window);

    expect(outcome.isRight(), isTrue);
    expect(ledger.all, [fajrAt(fajr)]);
  });
}
