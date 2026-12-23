import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/prayer_result.dart';
import 'package:fpdart/fpdart.dart';

/// History of the non-Fajr alarms. Fajr has its own ledger and streak.
abstract interface class PrayerResultRepository {
  Future<Either<Failure, List<PrayerResult>>> getAll();

  /// Replaces the entry under [key] with what [change] returns, without letting
  /// another write slip in between.
  Future<Either<Failure, Unit>> update(
    String key,
    PrayerResult Function(PrayerResult? current) change,
  );

  Future<Either<Failure, Unit>> removeWhere(
    bool Function(PrayerResult result) test,
  );

  Stream<void> get changes;
}
