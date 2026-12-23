import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:flutter/services.dart';

/// Platform channel data source for native Android & iOS alarm operations.
class AlarmPlatformDataSource {
  AlarmPlatformDataSource({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  /// Canonical MethodChannel name shared with Android Kotlin & iOS Swift.
  static const String channelName = 'com.elgenius.fajralarm/alarm_platform';

  final MethodChannel _channel;

  Future<void> syncAlarms(List<PlannedAlarmOccurrence> alarms) async {
    await _channel.invokeMethod<void>('syncAlarms', <String, Object?>{
      'alarms': <Map<String, Object?>>[
        for (final PlannedAlarmOccurrence a in alarms)
          <String, Object?>{
            'prayer': a.prayer.name,
            'scheduledAtEpochMillis': a.scheduledAt.millisecondsSinceEpoch,
            'strictness': a.strictness.name,
          },
      ],
    });
  }

  Future<void> scheduleDryRunAlarm({required DateTime scheduledAt}) async {
    await _channel.invokeMethod<void>('scheduleDryRunAlarm', <String, Object?>{
      'scheduledAtEpochMillis': scheduledAt.millisecondsSinceEpoch,
    });
  }

  Future<void> cancelDryRunAlarm() async {
    await _channel.invokeMethod<void>('cancelDryRunAlarm');
  }

  Future<void> endActiveAlarm({
    required Prayer prayer,
    DateTime? scheduledAt,
    required bool isDryRun,
  }) async {
    await _channel.invokeMethod<void>('endActiveAlarm', <String, Object?>{
      'prayer': prayer.name,
      'scheduledAtEpochMillis': scheduledAt?.millisecondsSinceEpoch,
      'isDryRun': isDryRun,
    });
  }

  Future<void> scheduleSnoozeAlarm({
    required DateTime at,
    required bool isDryRun,
    Prayer prayer = Prayer.fajr,
    DateTime? occurrenceAt,
    AlarmStrictness strictness = AlarmStrictness.strict,
  }) async {
    await _channel.invokeMethod<void>('scheduleSnoozeAlarm', <String, Object?>{
      'scheduledAtEpochMillis': at.millisecondsSinceEpoch,
      'isDryRun': isDryRun,
      'prayer': prayer.name,
      'occurrenceAtEpochMillis': occurrenceAt?.millisecondsSinceEpoch,
      'strictness': strictness.name,
    });
  }

  Future<void> cancelAllAlarms() async {
    await _channel.invokeMethod<void>('cancelAllAlarms');
  }

  Future<void> startRinging({
    required bool isDryRun,
    Prayer prayer = Prayer.fajr,
    DateTime? scheduledAt,
    AlarmStrictness strictness = AlarmStrictness.strict,
  }) async {
    await _channel.invokeMethod<void>('startRinging', <String, Object?>{
      'isDryRun': isDryRun,
      'prayer': prayer.name,
      'scheduledAtEpochMillis': scheduledAt?.millisecondsSinceEpoch,
      'strictness': strictness.name,
    });
  }

  Future<void> stopRinging() async {
    await _channel.invokeMethod<void>('stopRinging');
  }

  Future<void> muteRingingAudio() async {
    await _channel.invokeMethod<void>('muteRingingAudio');
  }

  Future<void> unmuteRingingAudio() async {
    await _channel.invokeMethod<void>('unmuteRingingAudio');
  }

  Future<void> enableScreenPinning() async {
    await _channel.invokeMethod<void>('enableScreenPinning');
  }

  Future<void> disableScreenPinning() async {
    await _channel.invokeMethod<void>('disableScreenPinning');
  }

  Future<bool> canUseFullScreenIntent() async {
    final result = await _channel.invokeMethod<bool>('canUseFullScreenIntent');
    return result ?? false;
  }

  Future<void> requestFullScreenIntentPermission() async {
    await _channel.invokeMethod<void>('requestFullScreenIntentPermission');
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    final result = await _channel.invokeMethod<bool>(
      'isIgnoringBatteryOptimizations',
    );
    return result ?? false;
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    await _channel.invokeMethod<void>('requestIgnoreBatteryOptimizations');
  }

  Future<Map<Object?, Object?>?> consumePendingAlarmTrigger() async {
    final result = await _channel.invokeMapMethod<Object?, Object?>(
      'consumePendingAlarmTrigger',
    );
    return result;
  }

  void setAlarmTriggeredHandler(
    void Function(Map<Object?, Object?> payload)? handler,
  ) {
    if (handler == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onAlarmTriggered') {
        handler(call.arguments as Map<Object?, Object?>? ?? const {});
      }
    });
  }
}
