import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/prayer_active_alarm_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/ring_session_repository.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fajr_alarm_config_mapping.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_alarm_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/update_fajr_alarm_config_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/sync_prayer_alarms_usecase.dart';
import 'package:fpdart/fpdart.dart';

/// Saves a prayer alarm, then re-syncs every prayer's native alarms. Fajr goes
/// through [UpdateFajrAlarmConfigUseCase], so the Pre-Fajr Lock Window blocks
/// it. Every other prayer is saved directly: the lock window does not apply.
/// Changing one prayer never cancels another prayer's alarms.
class UpdatePrayerAlarmUseCase {
  const UpdatePrayerAlarmUseCase({
    required this._alarms,
    required this._updateFajr,
    this._syncAlarms,
    this._activeAlarms,
    this._sessions,
  });

  final PrayerAlarmRepository _alarms;
  final UpdateFajrAlarmConfigUseCase _updateFajr;
  final SyncPrayerAlarmsUseCase? _syncAlarms;
  final PrayerActiveAlarmRepository? _activeAlarms;
  final RingSessionRepository? _sessions;

  Future<Either<Failure, Unit>> call({
    required PrayerAlarm alarm,
    DateTime? now,
    bool isChallengePending = false,
  }) async {
    final ActiveOccurrence? active = (await _activeAlarms?.readFor(
      alarm.prayer,
    ))?.getOrElse((_) => null);
    if (active != null && active.locks(alarm.prayer)) {
      return const Left(
        Failure.alarmActive(
          message: 'This alarm cannot be changed while it rings or is snoozed.',
        ),
      );
    }
    final saved = await _save(
      alarm: alarm,
      now: now,
      isChallengePending: isChallengePending,
    );
    if (saved.isLeft()) {
      return saved;
    }
    // Turning a light alarm off while it rings or is snoozed also ends it.
    if (!alarm.isEnabled &&
        active != null &&
        active.prayer == alarm.prayer &&
        active.strictness == AlarmStrictness.light) {
      await _sessions?.stopRing(
        prayer: alarm.prayer,
        scheduledAt: active.scheduledAt,
      );
    }
    final synced = await _syncAlarms?.call(now: now);
    return synced == null ? saved : synced.map((_) => unit);
  }

  Future<Either<Failure, Unit>> _save({
    required PrayerAlarm alarm,
    DateTime? now,
    required bool isChallengePending,
  }) async {
    if (alarm.prayer != Prayer.fajr) {
      return _alarms.saveAlarm(alarm);
    }
    final settingsResult = await _alarms.getCalculationSettings();
    return settingsResult.fold(Left.new, (settings) async {
      final result = await _updateFajr(
        newConfig: fajrConfigFrom(settings, alarm),
        now: now,
        isChallengePending: isChallengePending,
      );
      if (result.isLeft()) {
        return result.map((_) => unit);
      }
      return _alarms.saveAlarm(alarm);
    });
  }
}
