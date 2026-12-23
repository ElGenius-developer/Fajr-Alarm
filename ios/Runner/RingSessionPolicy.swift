import Foundation

/// An occurrence that finished without the app: the raw values of the Dart
/// `AlarmOutcome` it maps to.
struct FinishedAlarmRecord: Equatable {
  let prayer: String
  let scheduledAtEpochMillis: Int64
  let outcome: String
  let atEpochMillis: Int64

  static let missed = "missed"
  static let stopped = "stopped"

  var dictionary: [String: Any] {
    [
      "prayer": prayer,
      "scheduledAtEpochMillis": scheduledAtEpochMillis,
      "outcome": outcome,
      "atEpochMillis": atEpochMillis,
    ]
  }
}

/// FR-8.1 to FR-8.3 over the records of an occurrence. A record whose fire time
/// passed is a ring that was used; postponing moves only the ones still ahead.
enum RingSessionPolicy {
  static let ringGap: TimeInterval = 5 * 60
  static let mediumMaxRings = 3
  static let strictUnansweredAfter: TimeInterval = 12 * 60 * 60
  private static let strictRingingWindow: TimeInterval = 5 * 60
  /// AlarmKit decides how long a ring lasts (the one and five minute cut-offs
  /// are Android's). This only covers the gap before a fired alarm shows as
  /// alerting.
  static let alertingSettle: TimeInterval = 10
  private static let backupMargin: TimeInterval = 4 * 60

  struct Move: Equatable {
    var cancel: [UUID] = []
    var add: [Date] = []
    var outcome: String?
  }

  /// A strict snooze the app took. AlarmKit is not moved: the cascade rings
  /// again at its own time.
  struct Snooze: Equatable {
    let at: Date
    let until: Date
  }

  static func ringsThrough(_ snooze: Snooze, _ record: FajrAlarmRecord) -> Bool {
    record.fireAt > snooze.at
  }

  private static func holds(_ snooze: Snooze, _ records: [FajrAlarmRecord], now: Date) -> Bool {
    now < snooze.until && !records.contains { ringsThrough(snooze, $0) && $0.fireAt <= now }
  }

  static func isStrict(_ strictness: String) -> Bool {
    strictness != "medium" && strictness != "light"
  }

  static func offsets(for strictness: String) -> [TimeInterval] {
    switch strictness {
    case "medium": return [0, ringGap, 2 * ringGap]
    case "light": return [0]
    default: return FajrCascadePolicy.cascadeOffsetsSeconds
    }
  }

  static func ringsUsed(_ records: [FajrAlarmRecord], now: Date) -> Int {
    records.filter { $0.fireAt <= now }.count
  }

  /// Rings still owed, moved to every five minutes from now. Used while the
  /// challenge is open and for a medium snooze, so no ring is ever dropped.
  static func postpone(_ records: [FajrAlarmRecord], now: Date) -> Move {
    let ahead = records.filter { $0.fireAt > now }
    let remaining = max(0, min(ahead.count, mediumMaxRings - ringsUsed(records, now: now)))
    return Move(
      cancel: records.map(\.id),
      add: (0..<remaining).map { now.addingTimeInterval(ringGap * Double($0 + 1)) })
  }

  static func leaveChallenge(_ records: [FajrAlarmRecord], now: Date) -> Move {
    var move = postpone(records, now: now)
    if move.add.isEmpty { move.outcome = FinishedAlarmRecord.missed }
    return move
  }

  static func snooze(_ records: [FajrAlarmRecord], strictness: String, now: Date) -> Move {
    if strictness == "light" {
      return Move(cancel: records.map(\.id), add: [now.addingTimeInterval(ringGap)])
    }
    let ahead = records.contains { $0.fireAt > now }
    return ahead ? postpone(records, now: now) : Move(cancel: records.map(\.id))
  }

  /// Stop ends a light alarm; on a medium one it silences the current ring and
  /// the later ones stay where they are.
  static func stop(_ records: [FajrAlarmRecord], strictness: String, now: Date) -> Move {
    let rung = records.filter { $0.fireAt <= now }.map(\.id)
    if strictness == "light" {
      return Move(cancel: records.map(\.id), outcome: FinishedAlarmRecord.stopped)
    }
    let ahead = records.contains { $0.fireAt > now }
    return Move(cancel: rung, outcome: ahead ? nil : FinishedAlarmRecord.missed)
  }

  /// A strict alarm the app silenced while a medium challenge is open must
  /// still ring afterwards: nil when one of its own rings is far enough ahead,
  /// otherwise the time of a backup ring.
  static func backupRing(
    _ records: [FajrAlarmRecord],
    holds: [String: Date],
    now: Date
  ) -> Date? {
    guard holds.values.contains(where: { $0 > now }) else { return nil }
    let ahead = records.contains { $0.fireAt > now.addingTimeInterval(backupMargin) }
    return ahead ? nil : now.addingTimeInterval(ringGap)
  }

  /// Medium and light occurrences nobody answered, plus strict non-Fajr ones
  /// left for half a day (the Fajr ledger settles Fajr).
  static func expired(
    _ records: [FajrAlarmRecord],
    holds: [String: Date],
    alerting: Set<UUID> = [],
    now: Date
  ) -> [AlarmOccurrenceKey] {
    let started = records.filter { !$0.isDryRun && $0.cascadeStart <= now }
    return Dictionary(grouping: started, by: \.occurrence).compactMap { key, items in
      guard let first = items.first, let last = items.map(\.fireAt).max() else { return nil }
      if isStrict(first.strictness) {
        let unanswered = now.timeIntervalSince(first.cascadeStart) >= strictUnansweredAfter
        return unanswered && first.prayer != PrayerNames.defaultPrayer ? key : nil
      }
      let silent =
        last.addingTimeInterval(alertingSettle) <= now
        && !items.contains { alerting.contains($0.id) }
      let held = (holds[key.storageKey] ?? .distantPast) > now
      return silent && !held ? key : nil
    }
  }

  /// The one occurrence the app shows as active, as the map Dart reads.
  static func active(
    _ records: [FajrAlarmRecord],
    holds: [String: Date],
    snoozes: [String: Snooze] = [:],
    alerting: Set<UUID> = [],
    now: Date
  ) -> [String: Any]? {
    let started = records.filter { $0.cascadeStart <= now }
    let candidates = Dictionary(grouping: started, by: \.occurrence)
      .sorted { $0.key.epochMillis > $1.key.epochMillis }
    for (key, items) in candidates {
      guard let first = items.first else { continue }
      let strict = isStrict(first.strictness)
      let window = strict ? strictRingingWindow : alertingSettle
      let next = items.map(\.fireAt).filter { $0 > now }.min()
      let isAlerting = items.contains { alerting.contains($0.id) }
      let snoozed =
        !isAlerting && next != nil
        && snoozes[key.storageKey].map { Self.holds($0, items, now: now) } == true
      let ringing =
        items.contains { $0.fireAt <= now && now.timeIntervalSince($0.fireAt) < window }
        || isAlerting
        || (strict && next != nil)
      let held = (holds[key.storageKey] ?? .distantPast) > now
      let state: String
      if held {
        state = "challenge"
      } else if snoozed {
        state = "snoozed"
      } else if ringing {
        state = "ringing"
      } else if next != nil {
        state = "snoozed"
      } else {
        continue
      }
      var map: [String: Any] = [
        "prayer": first.prayer,
        "scheduledAtEpochMillis": key.epochMillis,
        "strictness": first.strictness,
        "state": state,
        "ringsUsed": max(1, ringsUsed(items, now: now)),
        "isDryRun": first.isDryRun,
      ]
      if state == "snoozed", let next {
        map["nextRingAtEpochMillis"] = Int64((next.timeIntervalSince1970 * 1000).rounded())
      }
      return map
    }
    return nil
  }
}
