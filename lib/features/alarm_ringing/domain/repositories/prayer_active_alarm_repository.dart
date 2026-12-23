import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fpdart/fpdart.dart';

/// The active occurrence of one prayer, so another alarm that is also active
/// cannot hide it from the edit lock.
abstract interface class PrayerActiveAlarmRepository {
  Future<Either<Failure, ActiveOccurrence?>> readFor(Prayer prayer);
}
