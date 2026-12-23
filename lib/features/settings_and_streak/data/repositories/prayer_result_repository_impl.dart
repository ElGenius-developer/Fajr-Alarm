import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/settings_and_streak/data/datasources/prayer_result_local_data_source.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/prayer_result.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/prayer_result_repository.dart';
import 'package:fpdart/fpdart.dart';

class PrayerResultRepositoryImpl implements PrayerResultRepository {
  const PrayerResultRepositoryImpl(this._localDataSource);

  final HivePrayerResultLocalDataSource _localDataSource;

  @override
  Future<Either<Failure, List<PrayerResult>>> getAll() =>
      _guard(() async => _localDataSource.getAll());

  @override
  Future<Either<Failure, Unit>> update(
    String key,
    PrayerResult Function(PrayerResult? current) change,
  ) => _guard(() async {
    await _localDataSource.update(key, change);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> removeWhere(
    bool Function(PrayerResult result) test,
  ) => _guard(() async {
    await _localDataSource.removeWhere(test);
    return unit;
  });

  @override
  Stream<void> get changes => _localDataSource.changes;

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Right(await action());
    } on Exception catch (e) {
      return Left(Failure.cache(message: e.toString()));
    }
  }
}
