import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_schedule_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/get_next_fajr_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/is_within_pre_fajr_lock_window_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/update_fajr_alarm_config_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/update_prayer_alarm_usecase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../support/fake_prayer_alarm_repository.dart';

class MockPrayerScheduleRepository extends Mock
    implements PrayerScheduleRepository {}

void main() {
  late FakePrayerAlarmRepository alarms;
  late MockPrayerScheduleRepository scheduleRepository;
  late UpdatePrayerAlarmUseCase useCase;

  final now = DateTime(2026, 5, 2, 3, 50);
  final fajrAt = DateTime(2026, 5, 2, 4, 10);

  PrayerAlarm valid(Either<Failure, PrayerAlarm> r) =>
      r.getOrElse((f) => throw StateError('$f'));

  setUpAll(() {
    registerFallbackValue(const FajrAlarmConfig(latitude: 0, longitude: 0));
    registerFallbackValue(<PrayerSchedule>[]);
  });

  setUp(() {
    alarms = FakePrayerAlarmRepository();
    scheduleRepository = MockPrayerScheduleRepository();
    when(() => scheduleRepository.getNextScheduledAlarm())
        .thenAnswer((_) async => Right(fajrAt));
    when(() => scheduleRepository.saveNextScheduledAlarm(any()))
        .thenAnswer((_) async => const Right(unit));
    when(() => scheduleRepository.save30DaySchedule(any()))
        .thenAnswer((_) async => const Right(unit));
    when(() => scheduleRepository.saveAlarmConfig(any()))
        .thenAnswer((_) async => const Right(unit));
    useCase = UpdatePrayerAlarmUseCase(
      alarms: alarms,
      updateFajr: UpdateFajrAlarmConfigUseCase(
        repository: scheduleRepository,
        calculate30DaySchedule: Calculate30DayScheduleUseCase(
          scheduleRepository,
        ),
        getNextFajrAlarm: const GetNextFajrAlarmUseCase(),
        isWithinLockWindow: const IsWithinPreFajrLockWindowUseCase(),
      ),
    );
  });

  test('inside the Fajr lock window a Dhuhr edit is still saved', () async {
    final dhuhr = PrayerAlarm.defaultFor(Prayer.dhuhr)
        .withEnabled(isEnabled: true);

    final result = await useCase(alarm: dhuhr, now: now);

    expect(result, const Right<Failure, Unit>(unit));
    expect(alarms.alarms[Prayer.dhuhr], dhuhr);
  });

  test('inside the Fajr lock window a Fajr edit is blocked', () async {
    final fajr = PrayerAlarm.defaultFor(Prayer.fajr)
        .withEnabled(isEnabled: false);

    final result = await useCase(alarm: fajr, now: now);

    result.fold(
      (f) => expect(f, isA<LockWindowFailure>()),
      (_) => fail('Expected the lock window to block Fajr'),
    );
    expect(alarms.alarms[Prayer.fajr]!.isEnabled, isTrue);
  });

  test(
    'outside the lock window a Fajr edit is saved with its challenge',
    () async {
      final barcodeFajr = valid(
        PrayerAlarm.defaultFor(Prayer.fajr)
            .withChallenge(AlarmChallenge.barcode),
      );

      final result = await useCase(
        alarm: barcodeFajr,
        now: DateTime(2026, 5, 1, 12),
      );

      expect(result.isRight(), isTrue);
      expect(alarms.alarms[Prayer.fajr], barcodeFajr);
      verify(() => scheduleRepository.saveNextScheduledAlarm(any())).called(1);
    },
  );

  test('a Dhuhr edit does not touch the Fajr OS alarm', () async {
    await useCase(
      alarm: PrayerAlarm.defaultFor(Prayer.dhuhr),
      now: DateTime(2026, 5, 1, 12),
    );

    verifyNever(() => scheduleRepository.saveNextScheduledAlarm(any()));
  });
}
