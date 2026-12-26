import Foundation

struct PendingTrigger: Equatable {
  let prayer: String
  let scheduledAtEpochMillis: Int64
  let strictness: String
  let isDryRun: Bool
  let snoozeUsed: Bool

  var occurrence: AlarmOccurrenceKey {
    AlarmOccurrenceKey(
      prayer: prayer,
      cascadeStart: Date(timeIntervalSince1970: Double(scheduledAtEpochMillis) / 1000)
    )
  }

  /// The map handed to Dart, live and through `consumePendingAlarmTrigger`.
  var payload: [String: Any] {
    [
      "isDryRun": isDryRun,
      "snoozeUsed": snoozeUsed,
      "prayer": prayer,
      "scheduledAtEpochMillis": scheduledAtEpochMillis,
      "strictness": strictness,
    ]
  }

  init(
    prayer: String,
    scheduledAtEpochMillis: Int64,
    strictness: String,
    isDryRun: Bool,
    snoozeUsed: Bool
  ) {
    self.prayer = prayer
    self.scheduledAtEpochMillis = scheduledAtEpochMillis
    self.strictness = strictness
    self.isDryRun = isDryRun
    self.snoozeUsed = snoozeUsed
  }

  init(record: FajrAlarmRecord, now: Date, snoozed: Bool = false) {
    self.init(
      prayer: record.prayer,
      scheduledAtEpochMillis: record.occurrence.epochMillis,
      strictness: record.strictness,
      isDryRun: record.isDryRun,
      snoozeUsed: snoozed
        || FajrCascadePolicy.snoozeUsed(cascadeStart: record.cascadeStart, now: now)
    )
  }

  /// Entries stored by v1.0 only knew `isDryRun`: they are Fajr/strict.
  init?(stored: [String: Any]) {
    guard let isDryRun = stored["isDryRun"] as? Bool else { return nil }
    self.init(
      prayer: stored["prayer"] as? String ?? PrayerNames.defaultPrayer,
      scheduledAtEpochMillis: (stored["scheduledAtEpochMillis"] as? NSNumber)?.int64Value ?? 0,
      strictness: stored["strictness"] as? String ?? PrayerNames.defaultStrictness,
      isDryRun: isDryRun,
      snoozeUsed: stored["snoozeUsed"] as? Bool ?? false
    )
  }
}

/// Queue of alarms that fired while Dart was not listening, persisted so a
/// second alarm ringing during the first challenge is not lost.
final class PendingTriggerQueue {
  static let shared = PendingTriggerQueue(defaults: .standard)

  static let queueKey = "fajr_alarm_pending_trigger_queue"
  /// v1.0 stored a Bool flag here; the last dry-run flag told which kind rang.
  static let legacyFlagKey = "fajr_alarm_pending_trigger"
  static let legacyDryRunKey = "fajr_alarm_last_is_dry_run"

  private let defaults: UserDefaults
  private let lock = NSLock()

  init(defaults: UserDefaults) {
    self.defaults = defaults
  }

  /// Skips a trigger for an occurrence that is already waiting.
  func enqueue(_ trigger: PendingTrigger) {
    lock.withLock {
      var items = loadLocked()
      guard !items.contains(where: { $0.occurrence == trigger.occurrence }) else { return }
      items.append(trigger)
      saveLocked(items)
    }
  }

  /// The newest started occurrence comes first: it is the one ringing now.
  /// Triggers older than a record's lifetime belong to no live alarm.
  func dequeue(now: Date = Date()) -> PendingTrigger? {
    lock.withLock {
      let stored = loadLocked()
      let oldest = now.addingTimeInterval(-FajrCascadePolicy.recordLifetime)
        .timeIntervalSince1970 * 1000
      var items = stored.filter {
        $0.scheduledAtEpochMillis == 0 || Double($0.scheduledAtEpochMillis) >= oldest
      }
      let newest = items.indices.max {
        items[$0].scheduledAtEpochMillis < items[$1].scheduledAtEpochMillis
      }
      let next = newest.map { items.remove(at: $0) }
      if items.count != stored.count { saveLocked(items) }
      return next
    }
  }

  var isEmpty: Bool {
    lock.withLock { loadLocked().isEmpty }
  }

  func remove(where shouldRemove: (PendingTrigger) -> Bool) {
    lock.withLock {
      let items = loadLocked()
      let kept = items.filter { !shouldRemove($0) }
      if kept.count != items.count { saveLocked(kept) }
    }
  }

  func clear() {
    lock.withLock {
      defaults.removeObject(forKey: Self.queueKey)
      defaults.removeObject(forKey: Self.legacyFlagKey)
    }
  }

  private func loadLocked() -> [PendingTrigger] {
    var items: [PendingTrigger] = []
    switch defaults.object(forKey: Self.queueKey) {
    case let array as [[String: Any]]:
      items = array.compactMap(PendingTrigger.init(stored:))
    case let single as [String: Any]:
      items = [PendingTrigger(stored: single)].compactMap { $0 }
    default:
      break
    }
    if defaults.bool(forKey: Self.legacyFlagKey) {
      defaults.removeObject(forKey: Self.legacyFlagKey)
      items.append(
        PendingTrigger(
          prayer: PrayerNames.defaultPrayer,
          scheduledAtEpochMillis: 0,
          strictness: PrayerNames.defaultStrictness,
          isDryRun: defaults.bool(forKey: Self.legacyDryRunKey),
          snoozeUsed: false
        )
      )
      saveLocked(items)
    } else if defaults.object(forKey: Self.queueKey) is [String: Any] {
      saveLocked(items)
    }
    return items
  }

  private func saveLocked(_ items: [PendingTrigger]) {
    if items.isEmpty {
      defaults.removeObject(forKey: Self.queueKey)
    } else {
      defaults.set(items.map(\.payload), forKey: Self.queueKey)
    }
  }
}
