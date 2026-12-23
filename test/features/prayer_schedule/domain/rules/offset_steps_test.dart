import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/rules/offset_steps.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stepping stays inside 5 to 60 minutes', () {
    expect(lowerOffset(5), 5);
    expect(higherOffset(60), 60);
  });

  test('an old offset outside the range moves into it when stepped', () {
    expect(lowerOffset(90), 60);
    expect(higherOffset(90), 60);
    expect(higherOffset(3), 5);
    expect(higherOffset(7), 10);
    expect(lowerOffset(7), 5);
  });

  test('switching an old offset to another direction keeps it in range', () {
    const AlarmTiming old = AlarmTiming.relative(
      direction: AdhanOffsetDirection.before,
      minutes: 90,
    );

    final timing = withDirection(old, AdhanOffsetDirection.after);

    expect(
      timing,
      const AlarmTiming.relative(
        direction: AdhanOffsetDirection.after,
        minutes: 60,
      ),
    );
  });

  test('leaving "with the adhan" starts at 15 minutes', () {
    final timing = withDirection(
      AlarmTiming.atAdhan,
      AdhanOffsetDirection.before,
    );

    expect(
      timing,
      const AlarmTiming.relative(
        direction: AdhanOffsetDirection.before,
        minutes: 15,
      ),
    );
  });
}
