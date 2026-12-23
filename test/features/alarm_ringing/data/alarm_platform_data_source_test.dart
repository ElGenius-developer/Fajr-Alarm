import 'package:fajr_alarm/features/alarm_ringing/data/datasources/alarm_platform_data_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.elgenius.fajralarm/alarm_platform');
  late AlarmPlatformDataSource dataSource;
  late List<MethodCall> recordedCalls;

  setUp(() {
    recordedCalls = <MethodCall>[];
    dataSource = AlarmPlatformDataSource(channel: channel);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          recordedCalls.add(call);
          switch (call.method) {
            case 'canUseFullScreenIntent':
              return true;
            case 'isIgnoringBatteryOptimizations':
              return false;
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('AlarmPlatformDataSource MethodChannel contract', () {
    test(
      'syncAlarms sends the full desired set with prayer and strictness',
      () async {
        final at = DateTime.utc(2026, 11, 14, 4, 45);
        await dataSource.syncAlarms([
          PlannedAlarmOccurrence(
            prayer: Prayer.dhuhr,
            scheduledAt: at,
            strictness: AlarmStrictness.medium,
          ),
        ]);

        expect(recordedCalls.single.method, 'syncAlarms');
        expect(recordedCalls.single.arguments, <String, Object?>{
          'alarms': [
            <String, Object?>{
              'prayer': 'dhuhr',
              'scheduledAtEpochMillis': at.millisecondsSinceEpoch,
              'strictness': 'medium',
            },
          ],
        });
      },
    );

    test('scheduleDryRunAlarm sends only the time', () async {
      final at = DateTime.utc(2026, 11, 14, 4, 45);
      await dataSource.scheduleDryRunAlarm(scheduledAt: at);

      expect(recordedCalls.single.method, 'scheduleDryRunAlarm');
      expect(recordedCalls.single.arguments, <String, Object?>{
        'scheduledAtEpochMillis': at.millisecondsSinceEpoch,
      });
    });

    test('cancelDryRunAlarm uses its own channel method', () async {
      await dataSource.cancelDryRunAlarm();

      expect(recordedCalls.single.method, 'cancelDryRunAlarm');
    });

    test('endActiveAlarm names the occurrence it ends', () async {
      final at = DateTime.utc(2026, 11, 14, 12);
      await dataSource.endActiveAlarm(
        prayer: Prayer.dhuhr,
        scheduledAt: at,
        isDryRun: false,
      );

      expect(recordedCalls.single.method, 'endActiveAlarm');
      expect(recordedCalls.single.arguments, <String, Object?>{
        'prayer': 'dhuhr',
        'scheduledAtEpochMillis': at.millisecondsSinceEpoch,
        'isDryRun': false,
      });
    });

    test('cancelAllAlarms invokes cancelAllAlarms', () async {
      await dataSource.cancelAllAlarms();

      expect(recordedCalls, hasLength(1));
      expect(recordedCalls.first.method, 'cancelAllAlarms');
    });

    test('startRinging sends the ringing prayer, defaulting to Fajr', () async {
      await dataSource.startRinging(isDryRun: false);

      expect(recordedCalls, hasLength(1));
      expect(recordedCalls.first.method, 'startRinging');
      expect(recordedCalls.first.arguments, <String, Object?>{
        'isDryRun': false,
        'prayer': 'fajr',
        'scheduledAtEpochMillis': null,
        'strictness': 'strict',
      });
    });

    test('stopRinging invokes stopRinging', () async {
      await dataSource.stopRinging();

      expect(recordedCalls, hasLength(1));
      expect(recordedCalls.first.method, 'stopRinging');
    });

    test('muteRingingAudio invokes muteRingingAudio', () async {
      await dataSource.muteRingingAudio();

      expect(recordedCalls, hasLength(1));
      expect(recordedCalls.first.method, 'muteRingingAudio');
    });

    test('unmuteRingingAudio invokes unmuteRingingAudio', () async {
      await dataSource.unmuteRingingAudio();

      expect(recordedCalls, hasLength(1));
      expect(recordedCalls.first.method, 'unmuteRingingAudio');
    });

    test('enableScreenPinning invokes enableScreenPinning', () async {
      await dataSource.enableScreenPinning();

      expect(recordedCalls, hasLength(1));
      expect(recordedCalls.first.method, 'enableScreenPinning');
    });

    test('disableScreenPinning invokes disableScreenPinning', () async {
      await dataSource.disableScreenPinning();

      expect(recordedCalls, hasLength(1));
      expect(recordedCalls.first.method, 'disableScreenPinning');
    });

    test('canUseFullScreenIntent returns bool from channel', () async {
      final result = await dataSource.canUseFullScreenIntent();

      expect(result, isTrue);
      expect(recordedCalls.single.method, 'canUseFullScreenIntent');
    });

    test('requestFullScreenIntentPermission invokes channel', () async {
      await dataSource.requestFullScreenIntentPermission();

      expect(recordedCalls.single.method, 'requestFullScreenIntentPermission');
    });

    test('isIgnoringBatteryOptimizations returns bool from channel', () async {
      final result = await dataSource.isIgnoringBatteryOptimizations();

      expect(result, isFalse);
      expect(recordedCalls.single.method, 'isIgnoringBatteryOptimizations');
    });

    test('requestIgnoreBatteryOptimizations invokes channel', () async {
      await dataSource.requestIgnoreBatteryOptimizations();

      expect(recordedCalls.single.method, 'requestIgnoreBatteryOptimizations');
    });

    test('consumePendingAlarmTrigger returns pending payload map', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            recordedCalls.add(call);
            if (call.method == 'consumePendingAlarmTrigger') {
              return <String, dynamic>{'isDryRun': true};
            }
            return null;
          });

      final payload = await dataSource.consumePendingAlarmTrigger();

      expect(payload, <Object?, Object?>{'isDryRun': true});
      expect(recordedCalls.single.method, 'consumePendingAlarmTrigger');
    });

    test('native trigger payload reaches Dart untouched', () async {
      Map<Object?, Object?>? received;
      dataSource.setAlarmTriggeredHandler((payload) => received = payload);

      final ByteData message = const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onAlarmTriggered', <String, Object?>{
          'isDryRun': true,
          'snoozeUsed': true,
          'prayer': 'asr',
        }),
      );
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(channel.name, message, (_) {});

      expect(received?['snoozeUsed'], isTrue);
      expect(received?['prayer'], 'asr');
      dataSource.setAlarmTriggeredHandler(null);
    });

    test('propagates PlatformException from channel', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            throw PlatformException(
              code: 'ALARM_ERROR',
              message: 'Exact alarm failed',
            );
          });

      await expectLater(
        () => dataSource.syncAlarms(const []),
        throwsA(isA<PlatformException>()),
      );
    });
  });
}
