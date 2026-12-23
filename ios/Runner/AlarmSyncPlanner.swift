import Foundation

struct DesiredAlarm: Equatable {
  let prayer: String
  let scheduledAt: Date
  let strictness: String

  var occurrence: AlarmOccurrenceKey {
    AlarmOccurrenceKey(prayer: prayer, cascadeStart: scheduledAt)
  }
}

struct AlarmSyncPlan: Equatable {
  /// Nearest first.
  let toAdd: [DesiredAlarm]
  /// Occurrences nobody wants any more: removable even when adding fails.
  let unwantedRecordIds: [UUID]
  /// Old alarms of an occurrence that is being added again with another strictness.
  let replacedRecordIds: [UUID]
  let keptCount: Int
  let skippedPastCount: Int

  var recordIdsToRemove: [UUID] { unwantedRecordIds + replacedRecordIds }
}

/// Pure diff between what the app wants and what AlarmKit already holds, so
/// opening the app never reschedules alarms that are already correct.
enum AlarmSyncPlanner {
  static func plan(
    desired: [DesiredAlarm],
    registered: [FajrAlarmRecord],
    now: Date
  ) -> AlarmSyncPlan {
    let wanted = latestPerOccurrence(desired).sorted { $0.scheduledAt < $1.scheduledAt }
    let future = wanted.filter { $0.scheduledAt > now }

    let notStarted = registered.filter { !$0.isDryRun && $0.cascadeStart > now }
    let registeredByOccurrence = Dictionary(grouping: notStarted, by: \.occurrence)
    let wantedKeys = Set(future.map(\.occurrence))

    var toAdd: [DesiredAlarm] = []
    var replacedIds: [UUID] = []
    var kept = 0

    for alarm in future {
      let existing = registeredByOccurrence[alarm.occurrence] ?? []
      if isIntact(existing, strictness: alarm.strictness) {
        kept += 1
      } else {
        toAdd.append(alarm)
        replacedIds.append(
          contentsOf: existing.filter { !belongs($0, to: alarm.strictness) }.map(\.id))
      }
    }

    var unwantedIds: [UUID] = []
    for (key, records) in registeredByOccurrence where !wantedKeys.contains(key) {
      unwantedIds.append(contentsOf: records.map(\.id))
    }

    return AlarmSyncPlan(
      toAdd: toAdd,
      unwantedRecordIds: unwantedIds,
      replacedRecordIds: replacedIds,
      keptCount: kept,
      skippedPastCount: wanted.count - future.count
    )
  }

  /// A cascade cut short (crash, AlarmKit error) is topped up rather than kept
  /// half-armed; one registered with a different strictness is replaced.
  private static func isIntact(_ records: [FajrAlarmRecord], strictness: String) -> Bool {
    guard let first = records.first, records.allSatisfy({ $0.strictness == strictness }) else {
      return false
    }
    let expected = Set(
      RingSessionPolicy.offsets(for: strictness).map { Int(($0 * 1000).rounded()) })
    let present = Set(
      records.map { Int(($0.fireAt.timeIntervalSince(first.cascadeStart) * 1000).rounded()) }
    )
    // A medium or light occurrence armed with more rings (registered before
    // strictness levels) must lose the extra ones.
    return RingSessionPolicy.isStrict(strictness)
      ? expected.isSubset(of: present) : expected == present
  }

  private static func belongs(_ record: FajrAlarmRecord, to strictness: String) -> Bool {
    guard record.strictness == strictness else { return false }
    if RingSessionPolicy.isStrict(strictness) { return true }
    let offset = record.fireAt.timeIntervalSince(record.cascadeStart)
    return RingSessionPolicy.offsets(for: strictness).contains { abs($0 - offset) < 0.001 }
  }

  private static func latestPerOccurrence(_ desired: [DesiredAlarm]) -> [DesiredAlarm] {
    var byKey: [AlarmOccurrenceKey: DesiredAlarm] = [:]
    for alarm in desired { byKey[alarm.occurrence] = alarm }
    return Array(byKey.values)
  }
}
