import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/alarm_occurrence.dart';
import '../../domain/repositories/alarm_occurrence_repository.dart';
import '../datasources/alarm_occurrence_local_data_source.dart';

class AlarmOccurrenceRepositoryImpl implements AlarmOccurrenceRepository {
  const AlarmOccurrenceRepositoryImpl(this._localDataSource);

  final AlarmOccurrenceLocalDataSource _localDataSource;

  @override
  Future<Either<Failure, List<AlarmOccurrence>>> getAll() =>
      _guard(_localDataSource.getAll);

  @override
  Future<Either<Failure, Unit>> save(AlarmOccurrence occurrence) =>
      _guard(() async {
        await _localDataSource.save(occurrence);
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> remove(String key) => _guard(() async {
    await _localDataSource.remove(key);
    return unit;
  });

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Right(await action());
    } on Exception catch (e) {
      return Left(Failure.cache(message: e.toString()));
    }
  }
}
