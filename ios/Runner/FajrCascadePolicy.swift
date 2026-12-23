import Foundation

/// Decides which stored alarms a reschedule may replace and when Stop re-arms.
/// Every rule is scoped to one occurrence (prayer + cascadeStart) so a ringing
/// Dhuhr never suppresses, replaces or ends Fajr.
enum FajrCascadePolicy {
  static let rearmDelay: TimeInterval = 60
  static let rearmLookahead: TimeInterval = 120
  static let recordLifetime: TimeInterval = 12 * 60 * 60

  /// T0, T0+5m, then every 1m up to T0+15m.
  static let cascadeOffsetsSeconds: [TimeInterval] = [
    0, 300, 360, 420, 480, 540, 600, 660, 720, 780, 840, 900,
  ]

  static let snoozeOffset: TimeInterval = 300

  static func cascade(
    start: Date,
    prayer: String,
    strictness: String,
    isDryRun: Bool
  ) -> [FajrAlarmRecord] {
    RingSessionPolicy.offsets(for: strictness).map {
      FajrAlarmRecord(
        id: UUID(),
        fireAt: start.addingTimeInterval($0),
        cascadeStart: start,
        isDryRun: isDryRun,
        prayer: prayer,
        strictness: strictness
      )
    }
  }

  /// Only cascades of this prayer that have not started yet are replaced. A
  /// started cascade is the alarm currently waking the user: opening the app
  /// recomputes the schedule, and that must not silence today.
  static func recordsToReplace(
    _ records: [FajrAlarmRecord],
    prayer: String = PrayerNames.defaultPrayer,
    isDryRun: Bool,
    now: Date
  ) -> [FajrAlarmRecord] {
    records.filter {
      $0.prayer == prayer && $0.isDryRun == isDryRun && $0.cascadeStart > now
    }
  }

  static func liveRecords(_ records: [FajrAlarmRecord], now: Date) -> [FajrAlarmRecord] {
    records.filter { $0.cascadeStart > now.addingTimeInterval(-recordLifetime) }
  }

  /// The latest started cascade, optionally limited to one prayer. The global
  /// last-scheduled flag is wrong once a real reschedule lands after a dry run.
  static func ringingRecord(
    _ records: [FajrAlarmRecord],
    prayer: String? = nil,
    now: Date
  ) -> FajrAlarmRecord? {
    records
      .filter { $0.cascadeStart <= now && (prayer == nil || $0.prayer == prayer) }
      .max(by: { $0.cascadeStart < $1.cascadeStart })
  }

  static func ringingIsDryRun(
    _ records: [FajrAlarmRecord],
    prayer: String? = nil,
    now: Date
  ) -> Bool? {
    ringingRecord(records, prayer: prayer, now: now)?.isDryRun
  }

  static func records(
    _ records: [FajrAlarmRecord],
    in occurrence: AlarmOccurrenceKey
  ) -> [FajrAlarmRecord] {
    records.filter { $0.occurrence == occurrence }
  }

  /// Records of the started occurrences an end request targets. A given start
  /// time matches exactly; without one every started occurrence of the prayer.
  static func recordsToEnd(
    _ records: [FajrAlarmRecord],
    prayer: String,
    cascadeStartMillis: Int64?,
    isDryRun: Bool,
    now: Date
  ) -> [FajrAlarmRecord] {
    records.filter { record in
      guard record.prayer == prayer, record.isDryRun == isDryRun else { return false }
      if let cascadeStartMillis {
        return record.occurrence.epochMillis == cascadeStartMillis
      }
      return record.cascadeStart <= now
    }
  }

  /// Nil when the occurrence has not started, or one of its own alarms rings
  /// again soon anyway. Without a cascadeStart the latest started occurrence
  /// (of the prayer, when given) is used, which is what alarms registered by
  /// v1.0 carry.
  static func rearmRecord(
    _ records: [FajrAlarmRecord],
    prayer: String? = nil,
    cascadeStart: Date? = nil,
    now: Date
  ) -> FajrAlarmRecord? {
    let target: FajrAlarmRecord?
    if let cascadeStart, let prayer {
      let key = AlarmOccurrenceKey(prayer: prayer, cascadeStart: cascadeStart)
      target = records.first(where: { $0.occurrence == key && $0.cascadeStart <= now })
    } else {
      target = ringingRecord(records, prayer: prayer, now: now)
    }
    guard let latest = target else { return nil }

    let sameOccurrence = Self.records(records, in: latest.occurrence)
    let lookaheadEnd = now.addingTimeInterval(rearmLookahead)
    if sameOccurrence.contains(where: { $0.fireAt > now && $0.fireAt <= lookaheadEnd }) {
      return nil
    }
    return FajrAlarmRecord(
      id: UUID(),
      fireAt: now.addingTimeInterval(rearmDelay),
      cascadeStart: latest.cascadeStart,
      isDryRun: latest.isDryRun,
      prayer: latest.prayer,
      strictness: latest.strictness
    )
  }

  /// Generation counters only matter while a re-arm can still be in flight.
  static func liveGenerations(_ generations: [String: Int], now: Date) -> [String: Int] {
    let oldest = now.addingTimeInterval(-recordLifetime).timeIntervalSince1970 * 1000
    return generations.filter { entry in
      guard let millis = entry.key.split(separator: "|").last.flatMap({ Double($0) }) else {
        return false
      }
      return millis > oldest
    }
  }

  static func snoozeUsed(cascadeStart: Date, now: Date) -> Bool {
    now >= cascadeStart.addingTimeInterval(snoozeOffset)
  }
}
