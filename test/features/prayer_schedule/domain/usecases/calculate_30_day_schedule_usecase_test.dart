import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_calculation_settings.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_schedule_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class MockPrayerScheduleRepository extends Mock
    implements PrayerScheduleRepository {}

void main() {
  late MockPrayerScheduleRepository mockRepository;
  late Calculate30DayScheduleUseCase useCase;

  const cairo = PrayerCalculationSettings.cairo;

  setUpAll(() {
    registerFallbackValue(<PrayerSchedule>[]);
  });

  setUp(() {
    mockRepository = MockPrayerScheduleRepository();
    useCase = Calculate30DayScheduleUseCase(mockRepository);
  });

  group('Calculate30DayScheduleUseCase', () {
    test(
      'calculates 30 consecutive days offline and persists to repository',
      () async {
        when(() => mockRepository.save30DaySchedule(any()))
            .thenAnswer((_) async => const Right(unit));

        final startDate = DateTime(2026, 5, 1, 14, 30);
        final result = await useCase(settings: cairo, startDate: startDate);

        expect(result.isRight(), isTrue);
        result.fold((failure) => fail('Expected Right, got $failure'), (
          schedules,
        ) {
          expect(schedules, hasLength(30));
          expect(schedules.first.date, DateTime(2026, 5, 1));
          expect(schedules.last.date, DateTime(2026, 5, 30));
          for (final day in schedules) {
            expect(day.fajrTime.isBefore(day.sunriseTime), isTrue);
          }
        });
        verify(() => mockRepository.save30DaySchedule(any())).called(1);
      },
    );

    test('orders the five prayers and sunrise within each day', () async {
      final result = await useCase(
        settings: cairo,
        startDate: DateTime(2026, 5, 1),
        persist: false,
      );

      final days = result.getOrElse((_) => const []);
      expect(days, hasLength(30));
      for (final day in days) {
        final times = [
          day.fajrTime,
          day.sunriseTime,
          day.dhuhrTime,
          day.asrTime,
          day.maghribTime,
          day.ishaTime,
        ];
        for (var i = 1; i < times.length; i++) {
          expect(times[i].isAfter(times[i - 1]), isTrue, reason: '${day.date}');
        }
      }
    });

    test(
      'derives Jumuah from Friday Dhuhr and nothing on other days',
      () async {
        final result = await useCase(
          settings: cairo,
          startDate: DateTime(2026, 5, 1),
          persist: false,
        );

        final days = result.getOrElse((_) => const []);
        final friday = days.firstWhere(
          (d) => d.date.weekday == DateTime.friday,
        );
        final saturday = days.firstWhere(
          (d) => d.date.weekday == DateTime.saturday,
        );
        expect(friday.adhanOf(Prayer.jumuah), friday.dhuhrTime);
        expect(saturday.adhanOf(Prayer.jumuah), isNull);
      },
    );

    test('returns ValidationFailure when latitude is out of range', () async {
      const invalid = PrayerCalculationSettings(
        latitude: 95.0,
        longitude: 31.0,
      );

      final result = await useCase(settings: invalid, persist: false);

      expect(result, isA<Left<Failure, List<PrayerSchedule>>>());
      result.fold(
        (failure) => expect(failure, isA<ValidationFailure>()),
        (_) => fail('Expected Left'),
      );
      verifyNever(() => mockRepository.save30DaySchedule(any()));
    });

    test('returns ValidationFailure when longitude is out of range', () async {
      const invalid = PrayerCalculationSettings(
        latitude: 30.0,
        longitude: -181.0,
      );

      final result = await useCase(settings: invalid, persist: false);

      result.fold(
        (failure) => expect(failure, isA<ValidationFailure>()),
        (_) => fail('Expected Left'),
      );
    });

    test('returns CacheFailure if repository save fails', () async {
      when(() => mockRepository.save30DaySchedule(any())).thenAnswer(
        (_) async => const Left(Failure.cache(message: 'Hive write error')),
      );

      final result = await useCase(
        settings: cairo,
        startDate: DateTime(2026, 5, 1),
      );

      result.fold(
        (failure) => expect(failure, isA<CacheFailure>()),
        (_) => fail('Expected Left'),
      );
    });
  });
}
