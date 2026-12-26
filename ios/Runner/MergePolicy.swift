import Foundation

/// An occurrence that rings as part of its lead's alarm (FR-09). Dart decides
/// the merges; this only keeps them and ends the members with their lead.
struct MergedMember: Equatable {
  let prayer: String
  let scheduledAtEpochMillis: Int64
  let strictness: String

  var occurrence: AlarmOccurrenceKey {
    AlarmOccurrenceKey(prayer: prayer, epochMillis: scheduledAtEpochMillis)
  }

  var scheduledAt: Date {
    Date(timeIntervalSince1970: Double(scheduledAtEpochMillis) / 1000)
  }

  var dictionary: [String: Any] {
    [
      "prayer": prayer,
      "scheduledAtEpochMillis": scheduledAtEpochMillis,
      "strictness": strictness,
    ]
  }
}

extension MergedMember {
  init?(dictionary: [String: Any]) {
    guard
      let prayer = dictionary["prayer"] as? String,
      let millis = (dictionary["scheduledAtEpochMillis"] as? NSNumber)?.int64Value,
      let strictness = dictionary["strictness"] as? String
    else {
      return nil
    }
    self.init(prayer: prayer, scheduledAtEpochMillis: millis, strictness: strictness)
  }
}

struct MemberOutcome: Equatable {
  let member: MergedMember
  let outcome: String
}

/// What is left after members ended by themselves, and how each one ended.
struct FinishedMembers: Equatable {
  let merges: MergeGroups
  let members: [MemberOutcome]
}

/// Members by lead occurrence. A lead is never also a member, so the groups
/// cannot form a cycle.
struct MergeGroups: Equatable {
  private var byLead: [AlarmOccurrenceKey: [MergedMember]] = [:]

  init() {}

  init(stored: [String: Any]) {
    for (storageKey, value) in stored {
      guard
        let lead = AlarmOccurrenceKey(storageKey: storageKey),
        let entries = value as? [[String: Any]]
      else {
        continue
      }
      byLead[lead] = entries.compactMap(MergedMember.init(dictionary:))
    }
  }

  var stored: [String: [[String: Any]]] {
    Dictionary(
      uniqueKeysWithValues: byLead.map { ($0.key.storageKey, $0.value.map(\.dictionary)) })
  }

  var memberKeys: Set<AlarmOccurrenceKey> {
    Set(byLead.values.joined().map(\.occurrence))
  }

  /// Oldest first.
  func members(of lead: AlarmOccurrenceKey) -> [MergedMember] {
    byLead[lead] ?? []
  }

  func lead(of member: AlarmOccurrenceKey) -> AlarmOccurrenceKey? {
    byLead.first { $0.value.contains { $0.occurrence == member } }?.key
  }

  /// Newest first.
  func memberships(of prayer: String) -> [(member: MergedMember, lead: AlarmOccurrenceKey)] {
    byLead
      .flatMap { lead, members in members.map { (member: $0, lead: lead) } }
      .filter { $0.member.prayer == prayer }
      .sorted { $0.member.scheduledAtEpochMillis > $1.member.scheduledAtEpochMillis }
  }

  /// The member's own members move with it. Merging a lead into its own member
  /// swaps their roles.
  func merging(_ member: MergedMember, into lead: AlarmOccurrenceKey) -> MergeGroups {
    let key = member.occurrence
    guard key != lead else { return self }
    var next = self
    next.byLead = byLead.mapValues { members in
      members.filter { $0.occurrence != key && $0.occurrence != lead }
    }
    let moved = next.byLead.removeValue(forKey: key) ?? []
    next.byLead[lead] = ((next.byLead[lead] ?? []) + moved + [member])
      .sorted { $0.scheduledAtEpochMillis < $1.scheduledAtEpochMillis }
    next.byLead = next.byLead.filter { !$0.value.isEmpty }
    return next
  }

  /// Ending a lead drops its group without outcomes; ending a member removes
  /// only that member. `everyMemberOf` ends a prayer whose time is not known.
  func ending(
    _ keys: Set<AlarmOccurrenceKey>,
    everyMemberOf prayer: String? = nil
  ) -> MergeGroups {
    var next = MergeGroups()
    for (lead, members) in byLead where !keys.contains(lead) {
      let kept = members.filter { !keys.contains($0.occurrence) && $0.prayer != prayer }
      if !kept.isEmpty { next.byLead[lead] = kept }
    }
    return next
  }

  /// A light alarm is never "missed".
  func finishing(_ lead: AlarmOccurrenceKey, outcome: String) -> FinishedMembers {
    let finished = members(of: lead).map { member in
      let light = member.strictness == "light" && outcome == FinishedAlarmRecord.missed
      return MemberOutcome(member: member, outcome: light ? FinishedAlarmRecord.stopped : outcome)
    }
    return FinishedMembers(merges: ending([lead]), members: finished)
  }

  /// Members whose lead never ended. Fajr is left to its own ledger.
  func expiring(now: Date) -> FinishedMembers {
    let stale = byLead.values.joined()
      .filter { now.timeIntervalSince($0.scheduledAt) >= RingSessionPolicy.strictUnansweredAfter }
      .sorted { $0.scheduledAtEpochMillis < $1.scheduledAtEpochMillis }
    let outcomes = stale
      .filter { $0.prayer != PrayerNames.defaultPrayer }
      .map {
        MemberOutcome(
          member: $0,
          outcome: $0.strictness == "light"
            ? FinishedAlarmRecord.stopped : FinishedAlarmRecord.missed)
      }
    return FinishedMembers(merges: ending(Set(stale.map(\.occurrence))), members: outcomes)
  }
}

extension AlarmOccurrenceKey {
  init?(storageKey: String) {
    let parts = storageKey.split(separator: "|")
    guard parts.count == 2, let millis = Int64(parts[1]) else { return nil }
    self.init(prayer: String(parts[0]), epochMillis: millis)
  }
}

/// How things stood when an occurrence was absorbed into a lead.
struct MergeContext {
  let isNewMember: Bool
  /// The lead's challenge is open, so the merge stays quiet (FR-9.2).
  var held = false
  var alerting: Set<UUID> = []
}

struct LeadChange: Equatable {
  var add: [FajrAlarmRecord] = []
  /// Rings still ahead that would have made more than three.
  var cancel: [UUID] = []
  /// Used rings that stop counting towards the three.
  var restarted: [FajrAlarmRecord] = []
}

enum MergePolicy {
  /// Far enough ahead for AlarmKit to accept it, near enough to read as now.
  private static let atOnceDelay: TimeInterval = 3

  enum Absorb: Equatable {
    /// The occurrence keeps ringing by itself.
    case ignore
    case cancelMember
    /// The new lead is the old lead's member, so it has no rings of its own.
    case handOver
  }

  static func absorb(
    _ member: MergedMember,
    into lead: AlarmOccurrenceKey,
    records: [FajrAlarmRecord],
    merges: MergeGroups,
    due: Set<AlarmOccurrenceKey>,
    now: Date
  ) -> Absorb {
    let key = member.occurrence
    let testArm = records.contains { $0.isDryRun && ($0.occurrence == key || $0.occurrence == lead) }
    // Cancelling something still ahead would leave that prayer silent.
    guard key != lead, member.scheduledAt <= now, !testArm else { return .ignore }
    if merges.lead(of: key) == lead { return .cancelMember }
    if merges.lead(of: lead) == key { return due.contains(key) ? .handOver : .ignore }
    let known = merges.lead(of: key) != nil || records.contains { $0.occurrence == key }
    return known && due.contains(lead) ? .cancelMember : .ignore
  }

  /// The member's rings that outlast the lead's, under the lead's name, so a
  /// merge never makes the group fall silent sooner than its alarms would have.
  static func handedToLead(
    _ member: [FajrAlarmRecord],
    lead: [FajrAlarmRecord],
    now: Date
  ) -> [FajrAlarmRecord] {
    guard let template = lead.first, template.strictness != "light" else { return [] }
    let ahead = lead.map(\.fireAt).filter { $0 > now }
    let end = ahead.max() ?? now
    var times = Set(member.map(\.fireAt).filter { $0 > end }).sorted()
    if template.strictness == "medium" {
      // The latest ones are kept, so the group still ends when the member would.
      times = Array(times.suffix(max(0, RingSessionPolicy.mediumMaxRings - ahead.count)))
    }
    return times.map { ring(at: $0, like: template) }
  }

  static func leadChange(
    taking member: [FajrAlarmRecord],
    lead: [FajrAlarmRecord],
    _ context: MergeContext,
    now: Date
  ) -> LeadChange {
    if let template = lead.first, template.strictness == "medium" {
      if context.held {
        let restarted = context.isNewMember ? restartingCount(lead, now: now) : []
        return LeadChange(restarted: restarted.filter { !lead.contains($0) })
      }
      if context.isNewMember {
        return toppedUp(lead, like: template, taking: member, alerting: context.alerting, now: now)
      }
    }
    return LeadChange(add: handedToLead(member, lead: lead, now: now))
  }

  /// Three rings from the merge (FR-9.1), a sounding one being the first. A
  /// member cut off while sounding makes a quiet lead ring at once.
  private static func toppedUp(
    _ lead: [FajrAlarmRecord],
    like template: FajrAlarmRecord,
    taking member: [FajrAlarmRecord],
    alerting: Set<UUID>,
    now: Date
  ) -> LeadChange {
    let leadSounding = sounding(lead, alerting, now: now)
    let cutOff = leadSounding.isEmpty && !sounding(member, alerting, now: now).isEmpty
    let atOnce = cutOff ? [now.addingTimeInterval(atOnceDelay)] : []
    let ahead = lead.filter { $0.fireAt > now }.sorted { $0.fireAt < $1.fireAt }
    let taken = (leadSounding.isEmpty ? 0 : 1) + atOnce.count + ahead.count
    let end = (ahead.map(\.fireAt) + atOnce).max() ?? now
    var later = (0..<max(0, RingSessionPolicy.mediumMaxRings - taken)).map {
      end.addingTimeInterval(RingSessionPolicy.ringGap * Double($0 + 1))
    }
    // The group never ends sooner than the member would have.
    if let memberEnd = member.map(\.fireAt).max(), let last = later.last, memberEnd > last {
      later[later.count - 1] = memberEnd
    }
    let restarted = restartingCount(lead, now: now, counting: Set(leadSounding.map(\.id)))
    return LeadChange(
      add: (atOnce + later).map { ring(at: $0, like: template) },
      cancel: ahead.prefix(max(0, taken - RingSessionPolicy.mediumMaxRings)).map(\.id),
      restarted: restarted.filter { !lead.contains($0) })
  }

  private static func sounding(
    _ records: [FajrAlarmRecord], _ alerting: Set<UUID>, now: Date
  ) -> [FajrAlarmRecord] {
    records.filter { $0.fireAt <= now && alerting.contains($0.id) }
  }

  private static func ring(at fireAt: Date, like template: FajrAlarmRecord) -> FajrAlarmRecord {
    FajrAlarmRecord(
      id: UUID(), fireAt: fireAt, cascadeStart: template.cascadeStart, isDryRun: false,
      prayer: template.prayer, strictness: template.strictness)
  }

  /// A medium merge counts its three rings again (FR-9.1).
  static func restartingCount(
    _ records: [FajrAlarmRecord], now: Date, counting: Set<UUID> = []
  ) -> [FajrAlarmRecord] {
    records.map { record in
      guard record.strictness == "medium", record.fireAt <= now else { return record }
      var restarted = record
      restarted.countsTowardLimit = counting.contains(record.id)
      return restarted
    }
  }

  /// The old lead's rings, used and owed, under the new lead's name. Handing
  /// over cancels a sounding ring, so a medium or light lead rings it again at
  /// once; a strict one is rung by the app and only needs a ring ahead.
  static func handOver(
    _ records: [FajrAlarmRecord],
    to lead: MergedMember,
    alerting: Set<UUID> = [],
    held: Bool = false,
    now: Date
  ) -> [FajrAlarmRecord] {
    let cut = sounding(records, alerting, now: now).max { $0.fireAt < $1.fireAt }
    let atOnce = cut != nil && !held && !RingSessionPolicy.isStrict(lead.strictness)
    let owed = cut != nil && !records.contains { $0.fireAt > now }
    func moved(_ fireAt: Date, counts: Bool = true) -> FajrAlarmRecord {
      FajrAlarmRecord(
        id: UUID(), fireAt: fireAt, cascadeStart: lead.scheduledAt, isDryRun: false,
        prayer: lead.prayer, strictness: lead.strictness, countsTowardLimit: counts)
    }
    let kept = records.filter { !atOnce || $0.id != cut?.id }
      .map { moved($0.fireAt, counts: $0.countsTowardLimit) }
    if atOnce { return [moved(now.addingTimeInterval(atOnceDelay))] + kept }
    return owed ? kept + [moved(now.addingTimeInterval(RingSessionPolicy.ringGap))] : kept
  }
}

@MainActor
enum MergeExecutor {
  /// The lead takes over the member's later rings before `commit` cancels the
  /// member. False when they could not be added: nothing changed and the member
  /// rings by itself.
  static func absorb(
    _ member: AlarmOccurrenceKey,
    into lead: AlarmOccurrenceKey,
    _ context: MergeContext,
    _ registry: AlarmRegistry,
    stillWanted: () -> Bool,
    commit: () -> Void
  ) async -> Bool {
    let now = registry.now()
    let records = registry.load()
    let memberRecords = FajrCascadePolicy.records(records, in: member)
    let leadRecords = FajrCascadePolicy.records(records, in: lead)
    // With nothing known about the lead, cancelling the member could mean silence.
    guard !leadRecords.isEmpty || memberRecords.isEmpty else { return false }
    let change = MergePolicy.leadChange(
      taking: memberRecords, lead: leadRecords, context, now: now)
    guard
      await AlarmSyncExecutor.registerAll(change.add, registry, stillWanted: stillWanted)
    else {
      return false
    }
    registry.remove(Set(change.restarted.map(\.id)))
    change.restarted.forEach(registry.append)
    registry.cancel(change.cancel)
    registry.remove(Set(change.cancel))
    commit()
    return true
  }
}
