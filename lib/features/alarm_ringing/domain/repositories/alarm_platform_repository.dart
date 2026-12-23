import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../prayer_schedule/domain/entities/alarm_strictness.dart';
import '../../../prayer_schedule/domain/entities/prayer.dart';
import '../../../prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import '../entities/alarm_trigger.dart';

/// Platform-level alarm scheduling, ringing, audio-lock, and screen-pinning contract.
///
/// Pure Dart domain interface; platform implementations live in `data/`.
abstract class AlarmPlatformRepository {
  /// Makes the platform hold exactly [alarms] (the full desired set of real
  /// alarms). Native code keeps identical future entries, adds new ones and
  /// removes only not-yet-started ones that are no longer wanted; it never
  /// touches a ringing or snoozed occurrence or the dry run. Fails with
  /// [AlarmLimitReachedFailure] when the OS refuses more alarms (iOS).
  Future<Either<Failure, Unit>> syncAlarms(List<PlannedAlarmOccurrence> alarms);

  /// Schedules the 10-second dry-run alarm, replacing a pending one.
  Future<Either<Failure, Unit>> scheduleDryRunAlarm({
    required DateTime scheduledAt,
  });

  /// Cancels the dry-run alarm, never a real one. iOS also ends a dry run that
  /// already started.
  Future<Either<Failure, Unit>> cancelDryRunAlarm();

  /// Ends one started occurrence and its snooze. Other prayers' alarms stay.
  Future<Either<Failure, Unit>> endActiveAlarm({
    required Prayer prayer,
    DateTime? scheduledAt,
    required bool isDryRun,
  });

  /// Arms a native alarm that ends the snooze even if the app process dies
  /// (Android). iOS no-ops: its AlarmKit cascade already rings at T0+5m.
  Future<Either<Failure, Unit>> scheduleSnoozeAlarm({
    required DateTime at,
    required bool isDryRun,
    Prayer prayer = Prayer.fajr,
    DateTime? occurrenceAt,
    AlarmStrictness strictness = AlarmStrictness.strict,
  });

  /// Deliberate full reset: removes every native alarm including started ones
  /// and the dry run. No normal flow calls it.
  Future<Either<Failure, Unit>> cancelAllAlarms();

  /// Starts the native foreground ringing service / alarm audio engine.
  Future<Either<Failure, Unit>> startRinging({
    required bool isDryRun,
    Prayer prayer = Prayer.fajr,
    DateTime? scheduledAt,
    AlarmStrictness strictness = AlarmStrictness.strict,
  });

  /// Stops the native ringing service / alarm audio engine.
  Future<Either<Failure, Unit>> stopRinging();

  /// Temporarily mutes ringing audio (e.g., while emergency override is held).
  Future<Either<Failure, Unit>> muteRingingAudio();

  /// Restores ringing audio to full `STREAM_ALARM = 100%` volume.
  Future<Either<Failure, Unit>> unmuteRingingAudio();

  /// Enables screen pinning (`startLockTask` on Android; no-op on iOS).
  Future<Either<Failure, Unit>> enableScreenPinning();

  /// Disables screen pinning (`stopLockTask` on Android; no-op on iOS).
  Future<Either<Failure, Unit>> disableScreenPinning();

  /// Returns whether `USE_FULL_SCREEN_INTENT` is granted (Android 14+; `true` on older/iOS).
  Future<Either<Failure, bool>> canUseFullScreenIntent();

  /// Opens the system settings screen to grant Full-Screen Intent permission.
  Future<Either<Failure, Unit>> requestFullScreenIntentPermission();

  /// Returns whether battery optimizations are ignored for this app.
  Future<Either<Failure, bool>> isIgnoringBatteryOptimizations();

  /// Requests the system to ignore battery optimizations for this app.
  Future<Either<Failure, Unit>> requestIgnoreBatteryOptimizations();

  /// Returns and clears the oldest pending native alarm trigger, or null.
  /// Call again until null: a second alarm that fired while one rang waits.
  Future<Either<Failure, AlarmTrigger?>> consumePendingAlarmTrigger();

  /// Registers or clears a live callback when native alarms start ringing.
  void listenForAlarmTriggers(void Function(AlarmTrigger trigger)? onTriggered);
}
