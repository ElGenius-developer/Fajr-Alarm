import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/deferred_alarm_triggers.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/merged_fakes.dart';

void main() {
  test('a kept alarm keeps what merged into it later', () {
    final at = DateTime(2026, 5, 6, 12);
    final alone = AlarmTrigger(
      isDryRun: false,
      snoozeUsed: false,
      scheduledAt: at,
    );
    final deferred = DeferredAlarmTriggers()
      ..add(alone)
      ..add(alone.withMerged([dueAt(Prayer.asr, at)]))
      ..add(alone);

    expect(deferred.takeNext()?.merged.single.prayer, Prayer.asr);
    expect(deferred.takeNext(), isNull);
  });
}
