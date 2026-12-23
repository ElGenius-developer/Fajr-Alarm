import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/alarm_occurrence.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/prayer_result.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/streak_stats.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/user_settings.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_occurrence_repository.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/prayer_result_repository.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/settings_and_streak_repository.dart';
import 'package:fpdart/fpdart.dart';

class InMemoryAlarmOccurrenceRepository implements AlarmOccurrenceRepository {
  final Map<String, AlarmOccurrence> entries = {};

  List<AlarmOccurrence> get all => entries.values.toList();

  @override
  Future<Either<Failure, List<AlarmOccurrence>>> getAll() async => Right(all);

  @override
  Future<Either<Failure, Unit>> save(AlarmOccurrence occurrence) async {
    entries[occurrence.key] = occurrence;
    return const Right(unit);
  }

  @override
  Future<Either<Failure, Unit>> remove(String key) async {
    entries.remove(key);
    return const Right(unit);
  }
}

class InMemoryPrayerResultRepository implements PrayerResultRepository {
  final Map<String, PrayerResult> entries = {};
  Failure? failure;

  List<PrayerResult> get all => entries.values.toList();

  void add(PrayerResult result) => entries[result.key] = result;

  @override
  Future<Either<Failure, List<PrayerResult>>> getAll() async => _answer(all);

  @override
  Future<Either<Failure, Unit>> update(
    String key,
    PrayerResult Function(PrayerResult? current) change,
  ) async {
    if (failure == null) entries[key] = change(entries[key]);
    return _answer(unit);
  }

  @override
  Future<Either<Failure, Unit>> removeWhere(
    bool Function(PrayerResult result) test,
  ) async {
    if (failure == null) entries.removeWhere((_, result) => test(result));
    return _answer(unit);
  }

  @override
  Stream<void> get changes => const Stream<void>.empty();

  Either<Failure, T> _answer<T>(T value) => switch (failure) {
    null => Right(value),
    final error => Left(error),
  };
}

class InMemorySettingsAndStreakRepository
    implements SettingsAndStreakRepository {
  InMemorySettingsAndStreakRepository({
    this.settings = const UserSettings(),
    this.stats = const StreakStats(),
  });

  UserSettings settings;
  StreakStats stats;

  @override
  Future<Either<Failure, UserSettings>> getSettings() async => Right(settings);

  @override
  Future<Either<Failure, UserSettings>> saveSettings(UserSettings value) async {
    settings = value;
    return Right(value);
  }

  @override
  Future<Either<Failure, StreakStats>> getStreakStats() async => Right(stats);

  @override
  Future<Either<Failure, StreakStats>> saveStreakStats(
    StreakStats value,
  ) async {
    stats = value;
    return Right(value);
  }

  @override
  Future<Either<Failure, Unit>> scheduleDryRunAlarm({
    required DateTime scheduledAt,
  }) async => const Right(unit);

  @override
  Future<Either<Failure, Unit>> cancelDryRunAlarm() async => const Right(unit);
}

AlarmOccurrence fajrAt(
  DateTime scheduledAt, [
  OccurrenceStatus status = OccurrenceStatus.pending,
]) => AlarmOccurrence(
  prayerId: fajrPrayerId,
  scheduledAt: scheduledAt,
  status: status,
);
