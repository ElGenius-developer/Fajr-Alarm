import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/resolve_merged_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/merged_fakes.dart';

void main() {
  final noon = DateTime(2026, 5, 6, 12);
  final later = DateTime(2026, 5, 6, 12, 5);
  final latest = DateTime(2026, 5, 6, 12, 10);

  final dhuhr = dueAt(Prayer.dhuhr, noon, AlarmStrictness.medium);
  final asr = dueAt(Prayer.asr, later, AlarmStrictness.light);

  late FakeMergedAlarms native;
  late ResolveMergedAlarmUseCase resolve;

  AlarmTrigger arriving(DueOccurrence o, {bool isDryRun = false}) =>
      AlarmTrigger(
        isDryRun: isDryRun,
        snoozeUsed: false,
        prayer: o.prayer,
        scheduledAt: o.scheduledAt,
        strictness: o.strictness,
      );

  setUp(() {
    native = FakeMergedAlarms();
    resolve = ResolveMergedAlarmUseCase(native);
  });

  test('a lone alarm is returned with nothing merged', () async {
    native.add(dhuhr);

    final group = await resolve(arriving(dhuhr));

    expect(group.prayer, Prayer.dhuhr);
    expect(group.merged, isEmpty);
    expect(native.absorbed, isEmpty);
  });

  test('a lighter new alarm joins the one already ringing', () async {
    native
      ..add(dhuhr)
      ..add(asr);

    final group = await resolve(arriving(asr));

    expect(group.prayer, Prayer.dhuhr);
    expect(group.merged, [asr]);
    expect(native.absorbed, [(Prayer.asr, Prayer.dhuhr)]);
  });

  test('three due alarms end up in one group', () async {
    final maghrib = dueAt(Prayer.maghrib, latest, AlarmStrictness.medium);
    native
      ..add(dhuhr)
      ..add(asr)
      ..add(maghrib);

    final group = await resolve(arriving(maghrib));

    expect(group.prayer, Prayer.maghrib);
    expect(group.merged, [dhuhr, asr]);
  });

  test('a lead that gives way brings its own members along', () async {
    final strict = dueAt(Prayer.maghrib, latest);
    native
      ..add(dhuhr, merged: [asr])
      ..add(strict);

    final group = await resolve(arriving(strict));

    expect(group.prayer, Prayer.maghrib);
    expect(group.merged, [dhuhr, asr]);
    expect(native.absorbed, [(Prayer.dhuhr, Prayer.maghrib)]);
  });

  test('an alarm already merged is not absorbed again', () async {
    native.add(dhuhr, merged: [asr]);

    final group = await resolve(arriving(asr));

    expect(group.prayer, Prayer.dhuhr);
    expect(group.merged, [asr]);
    expect(native.absorbed, isEmpty);
  });

  test('the spent snooze of the lead is kept', () async {
    native
      ..add(dueAt(Prayer.fajr, noon), snoozeUsed: true)
      ..add(asr);

    final group = await resolve(arriving(asr));

    expect(group.snoozeUsed, isTrue);
  });

  group('with a challenge open', () {
    test('a lighter alarm merges into the open one', () async {
      native
        ..add(dhuhr)
        ..add(asr);

      final group = await resolve(arriving(asr), openChallenge: dhuhr);

      expect(group.prayer, Prayer.dhuhr);
      expect(group.merged, [asr]);
    });

    test('a stricter alarm is left to ring on its own', () async {
      final strict = dueAt(Prayer.asr, later);
      native
        ..add(dhuhr)
        ..add(strict);

      final group = await resolve(arriving(strict), openChallenge: dhuhr);

      expect(group.prayer, Prayer.dhuhr);
      expect(group.merged, isEmpty);
      expect(native.absorbed, isEmpty);
    });

    test('an open alarm native no longer holds absorbs nothing', () async {
      native.add(asr);

      final group = await resolve(arriving(asr), openChallenge: dhuhr);

      expect(group.prayer, Prayer.asr);
      expect(native.absorbed, isEmpty);
    });
  });

  group('falls back to the arriving alarm', () {
    test('when the due alarms cannot be read', () async {
      native
        ..add(dhuhr)
        ..failsToRead = true;

      final group = await resolve(arriving(asr));

      expect(group.prayer, Prayer.asr);
      expect(group.merged, isEmpty);
    });

    test('when an alarm cannot be absorbed', () async {
      native
        ..add(dhuhr)
        ..add(asr)
        ..failsToAbsorb = true;

      final group = await resolve(arriving(asr));

      expect(group.prayer, Prayer.asr);
      expect(group.merged, isEmpty);
    });
  });

  test('an alarm native does not hold as due is never absorbed', () async {
    native.add(dueAt(Prayer.maghrib, noon));

    final group = await resolve(arriving(asr));

    expect(group.prayer, Prayer.asr);
    expect(native.absorbed, isEmpty);
  });

  test('a dry run never merges', () async {
    native.add(dhuhr);

    final group = await resolve(arriving(asr, isDryRun: true));

    expect(group.prayer, Prayer.asr);
    expect(native.absorbed, isEmpty);
  });

  test('a trigger without a time means the due alarm of its prayer', () async {
    native
      ..add(dhuhr)
      ..add(asr);

    final group = await resolve(
      const AlarmTrigger(
        isDryRun: false,
        snoozeUsed: false,
        prayer: Prayer.asr,
        strictness: AlarmStrictness.light,
      ),
    );

    expect(group.prayer, Prayer.dhuhr);
    expect(group.merged, [asr]);
  });
}
