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
  /// How long a strict alarm that rang stays due, for example behind another one.
  private static let strictWaitingWindow: TimeInterval = 2 * 60 * 60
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
    records.filter { $0.fireAt <= now && $0.countsTowardLimit }.count
  }

  /// Rings still owed, moved to every five minutes from now. Used while the
  /// challenge is open and for a medium snooze, so no ring is ever dropped.
  static func postpone(_ records: [FajrAlarmRecord], now: Date) -> Move {
    let ahead = records.filter { $0.fireAt > now }
    let left = mediumMaxRings - ringsUsed(records, now: now)
    // After a merge restarted the count, more may be owed than is registered.
    let restarted = records.contains { !$0.countsTowardLimit }
    let remaining = max(0, restarted ? left : min(ahead.count, left))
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

  /// The one occurrence the app shows as active, as the map Dart reads. Asked
  /// for the prayer of a merged member, that member with its lead's state.
  static func active(
    _ records: [FajrAlarmRecord],
    prayer: String? = nil,
    holds: [String: Date],
    snoozes: [String: Snooze] = [:],
    merges: MergeGroups = MergeGroups(),
    alerting: Set<UUID> = [],
    now: Date
  ) -> [String: Any]? {
    let view = Snapshot(
      holds: holds, snoozes: snoozes, merges: merges, alerting: alerting, now: now)
    let started = view.started(records)
    for (key, items) in started.reversed() where prayer == nil || key.prayer == prayer {
      if let state = view.state(key, items) { return view.map(key, items, state) }
    }
    return prayer.flatMap { view.memberMap(of: $0, in: started) }
  }

  /// Every due occurrence that is not a member, oldest first.
  static func due(
    _ records: [FajrAlarmRecord],
    holds: [String: Date],
    snoozes: [String: Snooze] = [:],
    merges: MergeGroups = MergeGroups(),
    alerting: Set<UUID> = [],
    now: Date
  ) -> [[String: Any]] {
    let view = Snapshot(
      holds: holds, snoozes: snoozes, merges: merges, alerting: alerting, now: now)
    return view.started(records).compactMap { key, items in
      view.dueState(key, items).map { view.map(key, items, $0) }
    }
  }

  static func dueKeys(
    _ records: [FajrAlarmRecord],
    holds: [String: Date],
    snoozes: [String: Snooze] = [:],
    merges: MergeGroups = MergeGroups(),
    alerting: Set<UUID> = [],
    now: Date
  ) -> Set<AlarmOccurrenceKey> {
    let view = Snapshot(
      holds: holds, snoozes: snoozes, merges: merges, alerting: alerting, now: now)
    return Set(
      view.started(records).filter { view.dueState($0.key, $0.items) != nil }.map(\.key))
  }

  private struct Snapshot {
    let holds: [String: Date]
    let snoozes: [String: Snooze]
    let merges: MergeGroups
    let alerting: Set<UUID>
    let now: Date

    /// Started occurrences that ring by themselves, oldest first.
    func started(
      _ records: [FajrAlarmRecord]
    ) -> [(key: AlarmOccurrenceKey, items: [FajrAlarmRecord])] {
      let members = merges.memberKeys
      let started = records.filter { $0.cascadeStart <= now && !members.contains($0.occurrence) }
      return Dictionary(grouping: started, by: \.occurrence)
        .sorted { $0.key.epochMillis < $1.key.epochMillis }
        .map { (key: $0.key, items: $0.value) }
    }

    func state(_ key: AlarmOccurrenceKey, _ items: [FajrAlarmRecord]) -> String? {
      guard let first = items.first else { return nil }
      let strict = isStrict(first.strictness)
      let window = strict ? strictRingingWindow : alertingSettle
      let next = nextRing(items)
      let isAlerting = items.contains { alerting.contains($0.id) }
      let snoozed =
        !isAlerting && next != nil
        && snoozes[key.storageKey].map { RingSessionPolicy.holds($0, items, now: now) } == true
      let ringing =
        items.contains { $0.fireAt <= now && now.timeIntervalSince($0.fireAt) < window }
        || isAlerting
        || (strict && next != nil)
      if (holds[key.storageKey] ?? .distantPast) > now { return "challenge" }
      if snoozed { return "snoozed" }
      if ringing { return "ringing" }
      return next != nil ? "snoozed" : nil
    }

    /// Also counts a strict alarm that rang out and still waits for its challenge.
    func dueState(_ key: AlarmOccurrenceKey, _ items: [FajrAlarmRecord]) -> String? {
      if let state = state(key, items) { return state }
      guard let first = items.first, !first.isDryRun, isStrict(first.strictness),
        now.timeIntervalSince(first.cascadeStart) < strictWaitingWindow
      else {
        return nil
      }
      return "ringing"
    }

    func map(
      _ key: AlarmOccurrenceKey, _ items: [FajrAlarmRecord], _ state: String
    ) -> [String: Any] {
      guard let first = items.first else { return [:] }
      var map: [String: Any] = [
        "prayer": first.prayer,
        "scheduledAtEpochMillis": key.epochMillis,
        "strictness": first.strictness,
        "state": state,
        "ringsUsed": max(1, ringsUsed(items, now: now)),
        "isDryRun": first.isDryRun,
        "snoozeUsed": snoozes[key.storageKey] != nil
          || FajrCascadePolicy.snoozeUsed(cascadeStart: first.cascadeStart, now: now),
        "merged": merges.members(of: key).map(\.dictionary),
      ]
      if state == "snoozed", let next = nextRing(items) {
        map["nextRingAtEpochMillis"] = Int64((next.timeIntervalSince1970 * 1000).rounded())
      }
      return map
    }

    func memberMap(
      of prayer: String,
      in started: [(key: AlarmOccurrenceKey, items: [FajrAlarmRecord])]
    ) -> [String: Any]? {
      for (member, lead) in merges.memberships(of: prayer) {
        guard
          let group = started.first(where: { $0.key == lead }),
          let state = state(group.key, group.items)
        else {
          continue
        }
        var result = map(group.key, group.items, state)
        result.merge(member.dictionary) { _, own in own }
        result["merged"] = [[String: Any]]()
        return result
      }
      return nil
    }

    private func nextRing(_ items: [FajrAlarmRecord]) -> Date? {
      items.map(\.fireAt).filter { $0 > now }.min()
    }
  }
}
