import Foundation

#if canImport(AppIntents)
import AppIntents
#endif

#if canImport(AlarmKit)
import AlarmKit
#endif

#if canImport(AppIntents) && canImport(AlarmKit)
/// Carried by every alarm and intent so Stop and Open Challenge know which
/// occurrence they belong to. Alarms registered before these fields existed
/// decode as Fajr/strict with no start time.
@available(iOS 26.0, *)
struct FajrAlarmMetadata: AlarmMetadata {
  var prayer: String
  var strictness: String
  var cascadeStart: Double

  init(
    prayer: String = PrayerNames.defaultPrayer,
    strictness: String = PrayerNames.defaultStrictness,
    cascadeStart: Double = 0
  ) {
    self.prayer = prayer
    self.strictness = strictness
    self.cascadeStart = cascadeStart
  }

  private enum CodingKeys: String, CodingKey {
    case prayer, strictness, cascadeStart
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    prayer = try container.decodeIfPresent(String.self, forKey: .prayer) ?? PrayerNames.defaultPrayer
    strictness =
      try container.decodeIfPresent(String.self, forKey: .strictness) ?? PrayerNames.defaultStrictness
    cascadeStart = try container.decodeIfPresent(Double.self, forKey: .cascadeStart) ?? 0
  }
}

/// An unset `cascadeStart` (0) means an alarm from v1.0: the latest started
/// Fajr occurrence.
@available(iOS 26.0, *)
struct OpenFajrChallengeIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "Open Fajr Challenge"
  /// Starts in the background so the re-arm happens even if the unlock that
  /// `continueInForeground` asks for fails (sleeping user, Face ID can't see them).
  static var supportedModes: IntentModes = [.background, .foreground(.dynamic)]

  @Parameter(title: "Prayer", default: "fajr") var prayer: String
  @Parameter(title: "Strictness", default: "strict") var strictness: String
  @Parameter(title: "Cascade start", default: 0) var cascadeStart: Double

  init() {}

  init(prayer: String, strictness: String, cascadeStart: Date) {
    self.prayer = prayer
    self.strictness = strictness
    self.cascadeStart = cascadeStart.timeIntervalSince1970
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    let occurrence = AlarmOccurrenceRef(prayer: prayer, cascadeStartEpoch: cascadeStart)
    if RingSessionPolicy.isStrict(strictness) {
      await AlarmKitManager.rearmIfCascadeActive(occurrence)
    } else if let start = occurrence.cascadeStart {
      // Opening the challenge ends the alert, which must not read as ignored.
      await AlarmKitManager.perform(
        .hold, on: AlarmOccurrenceKey(prayer: prayer, cascadeStart: start))
    }
    AlarmKitManager.enqueueTrigger(for: occurrence)
    try await continueInForeground(alwaysConfirm: false)
    NotificationCenter.default.post(
      name: AlarmKitManager.openChallengeNotificationName,
      object: nil
    )
    return .result()
  }
}

/// Runs on the system Stop button without opening the app, so it also works
/// on a locked phone where Face ID fails (the sleeping user isn't looking).
/// The OS has already silenced the current alert; this keeps the sequence alive.
@available(iOS 26.0, *)
struct RearmFajrAlarmIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "Keep Prayer Alarm Ringing"

  @Parameter(title: "Prayer", default: "fajr") var prayer: String
  @Parameter(title: "Strictness", default: "strict") var strictness: String
  @Parameter(title: "Cascade start", default: 0) var cascadeStart: Double

  init() {}

  init(prayer: String, strictness: String, cascadeStart: Date) {
    self.prayer = prayer
    self.strictness = strictness
    self.cascadeStart = cascadeStart.timeIntervalSince1970
  }

  func perform() async throws -> some IntentResult {
    let occurrence = AlarmOccurrenceRef(prayer: prayer, cascadeStartEpoch: cascadeStart)
    guard !RingSessionPolicy.isStrict(strictness), let start = occurrence.cascadeStart else {
      await AlarmKitManager.rearmIfCascadeActive(occurrence)
      return .result()
    }
    await AlarmKitManager.perform(
      .stop, on: AlarmOccurrenceKey(prayer: prayer, cascadeStart: start))
    return .result()
  }
}

/// The light alarm's snooze button. AlarmKit does not run it before the first
/// unlock after a restart.
@available(iOS 26.0, *)
struct SnoozeRingIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "Snooze Prayer Alarm"

  @Parameter(title: "Prayer", default: "fajr") var prayer: String
  @Parameter(title: "Cascade start", default: 0) var cascadeStart: Double

  init() {}

  init(prayer: String, cascadeStart: Date) {
    self.prayer = prayer
    self.cascadeStart = cascadeStart.timeIntervalSince1970
  }

  func perform() async throws -> some IntentResult {
    await AlarmKitManager.perform(
      .snooze,
      on: AlarmOccurrenceKey(
        prayer: prayer, cascadeStart: Date(timeIntervalSince1970: cascadeStart)))
    return .result()
  }
}
#endif

struct AlarmOccurrenceRef {
  let prayer: String
  let cascadeStartEpoch: Double

  var cascadeStart: Date? {
    cascadeStartEpoch > 0 ? Date(timeIntervalSince1970: cascadeStartEpoch) : nil
  }
}
