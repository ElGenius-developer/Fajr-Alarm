import AVFoundation
import Flutter
import Foundation
import UIKit

#if canImport(AlarmKit)
import AlarmKit
#endif

/// Manages the `com.elgenius.fajralarm/alarm_platform` and
/// `com.elgenius.fajralarm/onboarding_permissions` MethodChannels on iOS 26+
/// using Apple's `AlarmKit`. Each prayer occurrence rings as a 12-alarm
/// Relentless Cascade ($T_0, T_0+5m, T_0+6m, \dots$); scheduling lives in
/// `AlarmKitManager+Scheduling.swift`.
final class AlarmKitManager {
  static let channelName = "com.elgenius.fajralarm/alarm_platform"
  static let permissionsChannelName = "com.elgenius.fajralarm/onboarding_permissions"
  static let openChallengeNotificationName = Notification.Name(
    "com.elgenius.fajralarm.openChallenge"
  )

  private var audioPlayer: AVAudioPlayer?
  private var isMuted = false
  private var isRinging = false
  private weak var methodChannel: FlutterMethodChannel?
  var handledAlertingAlarmIds: Set<UUID> = []
  private var alarmUpdatesTask: Task<Void, Never>?
  private var openChallengeObserver: NSObjectProtocol?
  private var didBecomeActiveObserver: NSObjectProtocol?
  private var audioInterruptionObserver: NSObjectProtocol?

  init() {
    openChallengeObserver = NotificationCenter.default.addObserver(
      forName: Self.openChallengeNotificationName,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.deliverPendingTriggerIfActive()
    }

    didBecomeActiveObserver = NotificationCenter.default.addObserver(
      forName: UIApplication.didBecomeActiveNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.deliverPendingTriggerIfActive()
    }

    audioInterruptionObserver = NotificationCenter.default.addObserver(
      forName: AVAudioSession.interruptionNotification,
      object: nil,
      queue: .main
    ) { [weak self] notification in
      self?.handleAudioSessionInterruption(notification)
    }

    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      alarmUpdatesTask = Task { @MainActor [weak self] in
        for await alarms in AlarmManager.shared.alarmUpdates {
          guard let self, !Task.isCancelled else { break }
          self.handleAlarmUpdates(alarms)
        }
      }
    }
    #endif
  }

  deinit {
    alarmUpdatesTask?.cancel()
    if let observer = openChallengeObserver {
      NotificationCenter.default.removeObserver(observer)
    }
    if let observer = didBecomeActiveObserver {
      NotificationCenter.default.removeObserver(observer)
    }
    if let observer = audioInterruptionObserver {
      NotificationCenter.default.removeObserver(observer)
    }
  }

  func attachChannel(_ channel: FlutterMethodChannel) {
    methodChannel = channel
    deliverPendingTriggerIfActive()
  }

  #if canImport(AlarmKit)
  @available(iOS 26.0, *)
  @MainActor
  private func handleAlarmUpdates(_ alarms: [Alarm]) {
    let newlyAlerting = alarms.filter {
      $0.state == .alerting && !handledAlertingAlarmIds.contains($0.id)
    }
    guard !newlyAlerting.isEmpty else {
      return
    }
    for alarm in newlyAlerting {
      handledAlertingAlarmIds.insert(alarm.id)
      enqueueTrigger(forAlertingAlarm: alarm.id)
    }
    if UIApplication.shared.applicationState == .active {
      // Medium and light ring as system alarms; only strict rings in the app.
      for alarm in newlyAlerting where isStrictAlarm(alarm.id) {
        silenceStrictAlarm(alarm.id)
      }
      deliverPendingTriggerIfActive()
    }
  }

  /// Alarms ringing right now that the update stream has not reported yet are
  /// queued and silenced, so a consume right after launch still finds them.
  @available(iOS 26.0, *)
  @MainActor
  private func stopCurrentlyAlertingAlarms() {
    let alarms = (try? AlarmManager.shared.alarms) ?? []
    for alarm in alarms where alarm.state == .alerting {
      if !handledAlertingAlarmIds.contains(alarm.id) {
        enqueueTrigger(forAlertingAlarm: alarm.id)
      }
      handledAlertingAlarmIds.insert(alarm.id)
      if isStrictAlarm(alarm.id) {
        silenceStrictAlarm(alarm.id)
      }
    }
  }

  @available(iOS 26.0, *)
  @MainActor
  private func silenceStrictAlarm(_ id: UUID) {
    try? AlarmManager.shared.stop(id: id)
    // The app, still counting its own five minutes down, would leave this ring silent.
    if !isRinging, ringsThroughSnooze(id) {
      startForegroundAudio()
    }
    Task { @MainActor in await Self.armBackupRing(for: id) }
  }

  private func ringsThroughSnooze(_ id: UUID) -> Bool {
    guard
      let record = AlarmRecordStore.loadRecords().first(where: { $0.id == id }),
      let snooze = RingSessionStore.snoozes[record.occurrence.storageKey]
    else {
      return false
    }
    return RingSessionPolicy.ringsThrough(snooze, record)
  }

  private func isStrictAlarm(_ id: UUID) -> Bool {
    guard let record = AlarmRecordStore.loadRecords().first(where: { $0.id == id }) else {
      return true
    }
    return RingSessionPolicy.isStrict(record.strictness)
  }

  @available(iOS 26.0, *)
  @MainActor
  private func enqueueTrigger(forAlertingAlarm id: UUID) {
    let now = Date()
    let records = AlarmRecordStore.loadRecords()
    let record =
      records.first(where: { $0.id == id })
      ?? FajrCascadePolicy.ringingRecord(records, now: now)
    guard let record else {
      PendingTriggerQueue.shared.enqueue(
        PendingTrigger(
          prayer: PrayerNames.defaultPrayer,
          scheduledAtEpochMillis: 0,
          strictness: PrayerNames.defaultStrictness,
          isDryRun: false,
          snoozeUsed: false
        )
      )
      return
    }
    PendingTriggerQueue.shared.enqueue(RingSessionStore.trigger(for: record, now: now))
  }
  #endif

  /// A trigger migrated from v1.0 has no start time; the ringing record fills it in.
  private func takePendingTrigger() -> PendingTrigger? {
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      MainActor.assumeIsolated {
        stopCurrentlyAlertingAlarms()
        // A trigger of an alarm that already finished must not be handed out.
        Self.sweepExpired(now: Date())
      }
    }
    #endif
    guard let trigger = PendingTriggerQueue.shared.dequeue() else {
      return nil
    }
    guard trigger.scheduledAtEpochMillis == 0 else {
      return trigger
    }
    let ringing = FajrCascadePolicy.ringingRecord(
      AlarmRecordStore.loadRecords(),
      prayer: trigger.prayer,
      now: Date()
    )
    return ringing.map { RingSessionStore.trigger(for: $0, now: Date()) } ?? trigger
  }

  private func deliverPendingTriggerIfActive() {
    guard
      UIApplication.shared.applicationState == .active,
      let channel = methodChannel,
      let trigger = takePendingTrigger()
    else {
      return
    }
    channel.invokeMethod("onAlarmTriggered", arguments: trigger.payload) { callbackResult in
      if let callbackResult,
         !(callbackResult is NSNull),
         !(callbackResult is FlutterError) {
        PendingTriggerQueue.shared.enqueue(trigger)
      }
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "syncAlarms":
      handleSyncAlarms(call.arguments, result: result)

    case "scheduleDryRunAlarm":
      handleScheduleDryRun(call.arguments, result: result)

    case "cancelDryRunAlarm":
      handleCancelDryRun(result: result)

    case "endActiveAlarm":
      handleEndActiveAlarm(call.arguments, result: result)

    case "scheduleSnoozeAlarm":
      // The AlarmKit cascade already rings at T0+5m whether or not the app lives.
      recordStrictSnooze(arguments: call.arguments)
      result(nil)

    case "cancelAllAlarms":
      handleCancelAllAlarms(result: result)

    case "snoozeAlarm", "stopRing", "holdForChallenge", "leaveChallenge":
      guard let command = RingCommand(rawValue: call.method) else {
        result(FlutterMethodNotImplemented)
        return
      }
      handleRingCommand(command, arguments: call.arguments, result: result)

    case "getActiveAlarm":
      result(activeAlarm(prayer: (call.arguments as? [String: Any])?["prayer"] as? String))

    case "getActiveAlarms":
      result(activeAlarms())

    case "absorbAlarm":
      handleAbsorbAlarm(call.arguments, result: result)

    case "takeFinishedAlarms":
      MainActor.assumeIsolated { result(takeFinishedAlarms()) }

    case "startRinging":
      startForegroundAudio()
      result(nil)

    case "stopRinging":
      stopForegroundAudio()
      result(nil)

    case "muteRingingAudio":
      isMuted = true
      audioPlayer?.volume = 0.0
      result(nil)

    case "unmuteRingingAudio":
      isMuted = false
      audioPlayer?.volume = 1.0
      if isRinging && audioPlayer?.isPlaying != true {
        audioPlayer?.play()
      }
      result(nil)

    case "enableScreenPinning",
         "disableScreenPinning",
         "requestFullScreenIntentPermission",
         "requestIgnoreBatteryOptimizations":
      result(nil)

    case "canUseFullScreenIntent",
         "isIgnoringBatteryOptimizations":
      result(true)

    case "consumePendingAlarmTrigger":
      result(takePendingTrigger()?.payload)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func startForegroundAudio() {
    isRinging = true
    isMuted = false
    configurePlaybackSession()

    if audioPlayer == nil {
      let wavData = Self.makeAlarmToneWavData()
      if let player = try? AVAudioPlayer(data: wavData, fileTypeHint: AVFileType.wav.rawValue) {
        player.numberOfLoops = -1
        audioPlayer = player
      }
    }

    guard let player = audioPlayer else {
      return
    }
    player.volume = 1.0
    player.prepareToPlay()
    if !player.isPlaying {
      player.currentTime = 0
      player.play()
    }
  }

  func stopForegroundAudio() {
    isRinging = false
    isMuted = false
    audioPlayer?.stop()
    audioPlayer?.currentTime = 0
  }

  private func configurePlaybackSession() {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
    try? session.setActive(true)
  }

  private func handleAudioSessionInterruption(_ notification: Notification) {
    guard
      isRinging,
      let userInfo = notification.userInfo,
      let rawType = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
      let interruptionType = AVAudioSession.InterruptionType(rawValue: rawType),
      interruptionType == .ended
    else {
      return
    }
    configurePlaybackSession()
    audioPlayer?.volume = isMuted ? 0.0 : 1.0
    if audioPlayer?.isPlaying != true {
      audioPlayer?.play()
    }
  }

  private static func makeAlarmToneWavData() -> Data {
    let sampleRate: UInt32 = 44_100
    let durationSeconds = 2.0
    let totalSamples = Int(Double(sampleRate) * durationSeconds)
    let numChannels: UInt16 = 1
    let bitsPerSample: UInt16 = 16
    let bytesPerSample = Int(bitsPerSample / 8)
    let dataSize = UInt32(totalSamples * bytesPerSample)
    let riffChunkSize = UInt32(36) + dataSize
    let byteRate = sampleRate * UInt32(numChannels) * UInt32(bytesPerSample)
    let blockAlign = numChannels * UInt16(bytesPerSample)

    var data = Data()
    data.reserveCapacity(44 + Int(dataSize))

    func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
      var little = value.littleEndian
      withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }

    data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // RIFF
    appendLittleEndian(riffChunkSize)
    data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // WAVE
    data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // fmt 
    appendLittleEndian(UInt32(16))
    appendLittleEndian(UInt16(1))
    appendLittleEndian(numChannels)
    appendLittleEndian(sampleRate)
    appendLittleEndian(byteRate)
    appendLittleEndian(blockAlign)
    appendLittleEndian(bitsPerSample)
    data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // data
    appendLittleEndian(dataSize)

    let slotDuration = 0.5
    let pulseDuration = 0.35
    let fadeDuration = 0.01
    let maxAmplitude = 0.85

    for i in 0..<totalSamples {
      let time = Double(i) / Double(sampleRate)
      let slotIndex = Int(time / slotDuration)
      let slotTime = time - Double(slotIndex) * slotDuration

      let int16Sample: Int16
      if slotTime < pulseDuration {
        let frequency = (slotIndex % 2 == 0) ? 880.0 : 1174.66
        let envelope: Double
        if slotTime < fadeDuration {
          envelope = slotTime / fadeDuration
        } else if slotTime > pulseDuration - fadeDuration {
          envelope = max(0.0, (pulseDuration - slotTime) / fadeDuration)
        } else {
          envelope = 1.0
        }
        let sampleValue = sin(2.0 * Double.pi * frequency * time) * maxAmplitude * envelope
        int16Sample = Int16(max(-1.0, min(1.0, sampleValue)) * Double(Int16.max))
      } else {
        int16Sample = 0
      }
      appendLittleEndian(int16Sample)
    }

    return data
  }

  func handleOnboardingPermissions(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "checkPermissions":
      result(currentPermissionsStatus())

    case "requestPermissions":
      Task { @MainActor in
        let cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
        if cameraStatus == .notDetermined {
          _ = await AVCaptureDevice.requestAccess(for: .video)
        }
        var shouldOpenSettings =
          AVCaptureDevice.authorizationStatus(for: .video) == .denied
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
          let state = AlarmManager.shared.authorizationState
          if state == .notDetermined {
            _ = try? await AlarmManager.shared.requestAuthorization()
          }
          if AlarmManager.shared.authorizationState == .denied {
            shouldOpenSettings = true
          }
        }
        #endif
        if shouldOpenSettings {
          await MainActor.run {
            if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
              UIApplication.shared.open(settingsUrl)
            }
          }
        }
        let updated = currentPermissionsStatus()
        await MainActor.run {
          result(updated)
        }
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func currentPermissionsStatus() -> [String: Bool] {
    let cameraGranted = AVCaptureDevice.authorizationStatus(for: .video) == .authorized
    var alarmGranted = false
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      alarmGranted = AlarmManager.shared.authorizationState == .authorized
    }
    #endif
    return [
      "fullScreenIntentGranted": true,
      "batteryOptimizationIgnored": true,
      "cameraGranted": cameraGranted,
      "alarmPermissionGranted": alarmGranted,
      "notificationsGranted": true,
    ]
  }
}
