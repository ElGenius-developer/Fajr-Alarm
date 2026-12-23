import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fpdart/fpdart.dart';

/// Read access to the active occurrence. It is held natively, so it is still
/// there after the app process restarts.
abstract interface class ActiveAlarmRepository {
  Future<Either<Failure, ActiveOccurrence?>> read();

  /// The current value on listen, then every change.
  Stream<ActiveOccurrence?> watch();
}
