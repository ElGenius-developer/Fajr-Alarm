import Foundation

/// The side effects of scheduling, injected so their ordering can be tested
/// without AlarmKit.
struct AlarmRegistry {
  var load: () -> [FajrAlarmRecord]
  var append: (FajrAlarmRecord) -> Void
  var remove: (Set<UUID>) -> Void
  var schedule: (FajrAlarmRecord) async throws -> Void
  var cancel: ([UUID]) -> Void
  var generation: () -> Int
  var isLimitError: (Error) -> Bool
  var now: () -> Date
  /// Merged into another alarm: it must not get rings of its own again.
  var isAbsorbed: (AlarmOccurrenceKey) -> Bool = { _ in false }
}

struct AlarmSyncResult {
  var added = 0
  var kept = 0
  var removed = 0
  var error: Error?
}

@MainActor
enum AlarmSyncExecutor {
  /// The record is written before AlarmKit hears of the alarm, so no alarm can
  /// exist without one. False when the alarm was withdrawn during the await.
  static func register(
    _ record: FajrAlarmRecord,
    _ registry: AlarmRegistry,
    stillWanted: () -> Bool
  ) async throws -> Bool {
    guard stillWanted() else { return false }
    registry.append(record)
    do {
      try await registry.schedule(record)
    } catch {
      registry.remove([record.id])
      throw error
    }
    guard stillWanted(), registry.load().contains(where: { $0.id == record.id }) else {
      registry.cancel([record.id])
      registry.remove([record.id])
      return false
    }
    return true
  }

  /// All or nothing. A time already past is only remembered: AlarmKit refuses it.
  static func registerAll(
    _ records: [FajrAlarmRecord],
    _ registry: AlarmRegistry,
    stillWanted: () -> Bool
  ) async -> Bool {
    var added: [UUID] = []
    do {
      for record in records {
        if record.fireAt <= registry.now() {
          registry.append(record)
        } else if try await !register(record, registry, stillWanted: stillWanted) {
          break
        }
        added.append(record.id)
      }
    } catch {
      NSLog("Merged alarm rings could not be added: \(error.localizedDescription)")
    }
    if added.count == records.count && stillWanted() { return true }
    registry.cancel(added)
    registry.remove(Set(added))
    return false
  }

  /// Adds first, nearest first, and removes afterwards. When adding fails the
  /// unwanted alarms still go; at AlarmKit's limit the replaced ones go too and
  /// the add is retried once.
  static func sync(_ desired: [DesiredAlarm], _ registry: AlarmRegistry) async -> AlarmSyncResult {
    let generation = registry.generation()
    let plan = AlarmSyncPlanner.plan(
      desired: desired, registered: registry.load(), now: registry.now())
    var result = AlarmSyncResult(kept: plan.keptCount)
    var hasRetried = false

    while true {
      result.added = 0
      do {
        for alarm in plan.toAdd where !registry.isAbsorbed(alarm.occurrence) {
          for record in missingRecords(of: alarm, in: registry.load())
          where record.fireAt > registry.now() {
            // AlarmKit rejects past dates with a generic error, hence the filter.
            let registered = try await register(record, registry) {
              registry.generation() == generation && !registry.isAbsorbed(alarm.occurrence)
            }
            // A full reset wins over a sync in flight.
            if !registered && registry.generation() != generation { return result }
          }
          result.added += 1
        }
        result.removed += discard(plan.recordIdsToRemove, registry)
        return result
      } catch {
        if registry.isLimitError(error) && !hasRetried {
          hasRetried = true
          result.removed += discard(plan.recordIdsToRemove, registry)
          continue
        }
        result.removed += discard(plan.unwantedRecordIds, registry)
        result.error = error
        return result
      }
    }
  }

  /// Removes every dry-run alarm, started or not.
  static func discardDryRuns(_ registry: AlarmRegistry) -> Set<AlarmOccurrenceKey> {
    let doomed = registry.load().filter(\.isDryRun)
    registry.cancel(doomed.map(\.id))
    registry.remove(Set(doomed.map(\.id)))
    return Set(doomed.map(\.occurrence))
  }

  private static func missingRecords(
    of alarm: DesiredAlarm,
    in records: [FajrAlarmRecord]
  ) -> [FajrAlarmRecord] {
    let existing = records.filter {
      !$0.isDryRun && $0.occurrence == alarm.occurrence && $0.strictness == alarm.strictness
    }
    return FajrCascadePolicy.cascade(
      start: alarm.scheduledAt,
      prayer: alarm.prayer,
      strictness: alarm.strictness,
      isDryRun: false
    ).filter { wanted in
      !existing.contains { abs($0.fireAt.timeIntervalSince(wanted.fireAt)) < 0.001 }
    }
  }

  /// Re-checks the clock: an occurrence that started while others were being
  /// added is ringing now and must stay. Returns how many occurrences went.
  private static func discard(_ ids: [UUID], _ registry: AlarmRegistry) -> Int {
    let now = registry.now()
    let targets = Set(ids)
    let doomed = registry.load().filter {
      targets.contains($0.id) && !$0.isDryRun && $0.cascadeStart > now
    }
    guard !doomed.isEmpty else { return 0 }
    registry.cancel(doomed.map(\.id))
    registry.remove(Set(doomed.map(\.id)))
    return Set(doomed.map(\.occurrence)).count
  }
}
