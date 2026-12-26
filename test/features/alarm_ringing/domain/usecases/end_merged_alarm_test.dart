import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_state_entity.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_status.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/complete_alarm_usecase.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/emergency_override_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/merged_fakes.dart';
import '../../support/recording_platform.dart';

void main() {
  final noon = DateTime(2026, 5, 6, 12);
  final now = DateTime(2026, 5, 6, 12, 10);

  late RecordingPlatform platform;

  AlarmStateEntity group({DateTime? memberAt}) => AlarmStateEntity(
    status: AlarmStatus.challengeActive,
    prayer: Prayer.dhuhr,
    scheduledAt: noon,
    merged: [dueAt(Prayer.asr, memberAt ?? noon), dueAt(Prayer.maghrib, noon)],
  );

  setUp(() => platform = RecordingPlatform());

  test('completing ends each member before the lead and stops once', () async {
    await CompleteAlarmUseCase(platform, now: () => now)(group());

    expect(platform.ended, [Prayer.asr, Prayer.maghrib, Prayer.dhuhr]);
    expect(platform.stops, 1);
  });

  test('a member whose time has not come is not ended', () async {
    final tomorrow = now.add(const Duration(days: 1));

    await CompleteAlarmUseCase(platform, now: () => now)(
      group(memberAt: tomorrow),
    );

    expect(platform.ended, [Prayer.maghrib, Prayer.dhuhr]);
  });

  test('an emergency override ends the whole group for one unit', () async {
    final result = await EmergencyOverrideUseCase(
      platform,
      now: () => now,
    ).completeOverride(group());

    expect(platform.ended, [Prayer.asr, Prayer.maghrib, Prayer.dhuhr]);
    expect(result.getOrElse((_) => group()).remainingEmergencyOverrides, 2);
  });
}
