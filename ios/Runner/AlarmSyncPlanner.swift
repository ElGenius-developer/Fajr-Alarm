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
  let recordIdsToRemove: [UUID]
  let keptCount: Int
  let skippedPastCount: Int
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
    var removeIds: [UUID] = []
    var kept = 0

    for alarm in future {
      let existing = registeredByOccurrence[alarm.occurrence] ?? []
      if isIntact(existing, strictness: alarm.strictness) {
        kept += 1
      } else {
        toAdd.append(alarm)
        removeIds.append(contentsOf: existing.map(\.id))
      }
    }

    for (key, records) in registeredByOccurrence where !wantedKeys.contains(key) {
      removeIds.append(contentsOf: records.map(\.id))
    }

    return AlarmSyncPlan(
      toAdd: toAdd,
      recordIdsToRemove: removeIds,
      keptCount: kept,
      skippedPastCount: wanted.count - future.count
    )
  }

  /// A cascade cut short (crash, AlarmKit error) is replaced rather than kept
  /// half-armed; so is one registered with a different strictness.
  private static func isIntact(_ records: [FajrAlarmRecord], strictness: String) -> Bool {
    guard let first = records.first, records.allSatisfy({ $0.strictness == strictness }) else {
      return false
    }
    let expected = Set(FajrCascadePolicy.cascadeOffsetsSeconds.map { Int(($0 * 1000).rounded()) })
    let present = Set(
      records.map { Int(($0.fireAt.timeIntervalSince(first.cascadeStart) * 1000).rounded()) }
    )
    return expected.isSubset(of: present)
  }

  private static func latestPerOccurrence(_ desired: [DesiredAlarm]) -> [DesiredAlarm] {
    var byKey: [AlarmOccurrenceKey: DesiredAlarm] = [:]
    for alarm in desired { byKey[alarm.occurrence] = alarm }
    return Array(byKey.values)
  }
}
