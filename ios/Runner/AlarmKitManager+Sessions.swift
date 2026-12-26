import Flutter
import Foundation

#if canImport(AlarmKit)
import AlarmKit
#endif

/// UserDefaults state of medium and light occurrences beyond their records.
enum RingSessionStore {
  private static let holdsKey = "fajr_alarm_challenge_holds"
  private static let finishedKey = "fajr_alarm_finished_occurrences"

  private static let snoozesKey = "fajr_alarm_strict_snoozes"
  private static let mergesKey = "fajr_alarm_merged_members"

  static var merges: MergeGroups {
    get { MergeGroups(stored: UserDefaults.standard.dictionary(forKey: mergesKey) ?? [:]) }
    set { UserDefaults.standard.set(newValue.stored, forKey: mergesKey) }
  }

  static var snoozes: [String: RingSessionPolicy.Snooze] {
    (UserDefaults.standard.dictionary(forKey: snoozesKey) as? [String: [Double]] ?? [:])
      .compactMapValues { times in
        guard times.count == 2 else { return nil }
        return RingSessionPolicy.Snooze(
          at: Date(timeIntervalSince1970: times[0]), until: Date(timeIntervalSince1970: times[1]))
      }
  }

  /// Past entries are dropped on the way: by then the cascade's own five-minute
  /// rule already says the snooze is used.
  static func setSnooze(_ snooze: RingSessionPolicy.Snooze?, for key: AlarmOccurrenceKey) {
    var updated = snoozes.filter { $0.value.until > Date() }
    updated[key.storageKey] = snooze
    UserDefaults.standard.set(
      updated.mapValues { [$0.at.timeIntervalSince1970, $0.until.timeIntervalSince1970] },
      forKey: snoozesKey)
  }

  static func clearSnoozes() {
    UserDefaults.standard.removeObject(forKey: snoozesKey)
  }

  static func trigger(for record: FajrAlarmRecord, now: Date) -> PendingTrigger {
    PendingTrigger(
      record: record, now: now, snoozed: snoozes[record.occurrence.storageKey] != nil)
  }

  static var holds: [String: Date] {
    (UserDefaults.standard.dictionary(forKey: holdsKey) as? [String: Double] ?? [:])
      .mapValues(Date.init(timeIntervalSince1970:))
  }

  static func setHold(_ until: Date?, for key: AlarmOccurrenceKey) {
    var stored = UserDefaults.standard.dictionary(forKey: holdsKey) as? [String: Double] ?? [:]
    stored[key.storageKey] = until?.timeIntervalSince1970
    UserDefaults.standard.set(stored, forKey: holdsKey)
  }

  static func addFinished(_ key: AlarmOccurrenceKey, outcome: String, at: Date) {
    let record = FinishedAlarmRecord(
      prayer: key.prayer,
      scheduledAtEpochMillis: key.epochMillis,
      outcome: outcome,
      atEpochMillis: Int64((at.timeIntervalSince1970 * 1000).rounded())
    )
    let stored = UserDefaults.standard.array(forKey: finishedKey) as? [[String: Any]] ?? []
    UserDefaults.standard.set(stored + [record.dictionary], forKey: finishedKey)
  }

  static func takeFinished() -> [[String: Any]] {
    let stored = UserDefaults.standard.array(forKey: finishedKey) as? [[String: Any]] ?? []
    UserDefaults.standard.removeObject(forKey: finishedKey)
    return stored
  }
}

enum RingCommand: String {
  case snooze = "snoozeAlarm"
  case stop = "stopRing"
  case hold = "holdForChallenge"
  case leave = "leaveChallenge"
}

extension AlarmKitManager {
  func handleRingCommand(_ command: RingCommand, arguments: Any?, result: @escaping FlutterResult) {
    let args = arguments as? [String: Any]
    guard
      let prayer = args?["prayer"] as? String,
      let millis = (args?["scheduledAtEpochMillis"] as? NSNumber)?.int64Value
    else {
      result(
        FlutterError(
          code: "INVALID_ARGS", message: "prayer and scheduledAtEpochMillis are required",
          details: nil))
      return
    }
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      let key = AlarmOccurrenceKey(prayer: prayer, epochMillis: millis)
      Task { @MainActor in
        await Self.perform(command, on: key)
        result(nil)
      }
      return
    }
    #endif
    result(nil)
  }

  func activeAlarm(prayer: String?) -> [String: Any]? {
    RingSessionPolicy.active(
      AlarmRecordStore.loadRecords(), prayer: prayer, holds: RingSessionStore.holds,
      snoozes: RingSessionStore.snoozes, merges: RingSessionStore.merges,
      alerting: currentAlertingIds(), now: Date())
  }

  func activeAlarms() -> [[String: Any]] {
    RingSessionPolicy.due(
      AlarmRecordStore.loadRecords(), holds: RingSessionStore.holds,
      snoozes: RingSessionStore.snoozes, merges: RingSessionStore.merges,
      alerting: currentAlertingIds(), now: Date())
  }

  private func currentAlertingIds() -> Set<UUID> {
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) { return Self.alertingIds() ?? [] }
    #endif
    return []
  }

  /// The cascade is left as it is; only the fact of the snooze is kept.
  func recordStrictSnooze(arguments: Any?) {
    let args = arguments as? [String: Any]
    guard let untilMillis = (args?["scheduledAtEpochMillis"] as? NSNumber)?.doubleValue else {
      return
    }
    let prayer = args?["prayer"] as? String ?? PrayerNames.defaultPrayer
    let now = Date()
    let records = AlarmRecordStore.loadRecords()
    let key =
      (args?["occurrenceAtEpochMillis"] as? NSNumber).map {
        AlarmOccurrenceKey(prayer: prayer, epochMillis: $0.int64Value)
      } ?? FajrCascadePolicy.ringingRecord(records, prayer: prayer, now: now)?.occurrence
    guard let key, !FajrCascadePolicy.records(records, in: key).isEmpty else { return }
    RingSessionStore.setSnooze(
      .init(at: now, until: Date(timeIntervalSince1970: untilMillis / 1000)), for: key)
  }

  @MainActor
  func takeFinishedAlarms() -> [[String: Any]] {
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) { Self.sweepExpired(now: Date()) }
    #endif
    return RingSessionStore.takeFinished()
  }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
extension AlarmKitManager {
  /// A command for a finished occurrence finds no records and does nothing.
  @MainActor
  static func perform(_ command: RingCommand, on key: AlarmOccurrenceKey) async {
    await rearmRunner.run {
      let now = Date()
      let records = FajrCascadePolicy.records(AlarmRecordStore.loadRecords(), in: key)
      guard
        !RingSessionStore.merges.memberKeys.contains(key),
        let first = records.first, !RingSessionPolicy.isStrict(first.strictness)
      else {
        return
      }
      let move: RingSessionPolicy.Move
      switch command {
      case .snooze:
        move = RingSessionPolicy.snooze(records, strictness: first.strictness, now: now)
      case .stop:
        move = RingSessionPolicy.stop(records, strictness: first.strictness, now: now)
      case .hold:
        move = RingSessionPolicy.postpone(records, now: now)
      case .leave:
        // Only a challenge that was open can be left.
        guard RingSessionStore.holds[key.storageKey] != nil else { return }
        move = RingSessionPolicy.leaveChallenge(records, now: now)
      }
      // An answered ring must not be offered to the app again.
      if command == .snooze || command == .stop {
        PendingTriggerQueue.shared.remove { $0.occurrence == key }
      }
      RingSessionStore.setHold(
        command == .hold ? now.addingTimeInterval(RingSessionPolicy.ringGap) : nil, for: key)
      await apply(move, to: first, records: records)
    }
  }

  /// Adds before cancelling, so a failure leaves the old rings in place. Rung
  /// records stay in the store: they are how the used rings are counted.
  @MainActor
  private static func apply(
    _ move: RingSessionPolicy.Move,
    to first: FajrAlarmRecord,
    records: [FajrAlarmRecord]
  ) async {
    let now = Date()
    let generation = AlarmRecordStore.globalGeneration
    let occurrenceGeneration = AlarmRecordStore.generation(of: first.occurrence)
    do {
      for fireAt in move.add {
        let record = FajrAlarmRecord(
          id: UUID(), fireAt: fireAt, cascadeStart: first.cascadeStart,
          isDryRun: first.isDryRun, prayer: first.prayer, strictness: first.strictness)
        _ = try await AlarmSyncExecutor.register(record, registry) {
          AlarmRecordStore.globalGeneration == generation
            && AlarmRecordStore.generation(of: first.occurrence) == occurrenceGeneration
        }
      }
    } catch {
      NSLog("Prayer alarm could not be moved: \(error.localizedDescription)")
      return
    }
    let cancelled = records.filter { move.cancel.contains($0.id) }
    AlarmKitScheduler.cancel(ids: cancelled.map(\.id))
    AlarmRecordStore.remove(ids: Set(cancelled.filter { $0.fireAt > now }.map(\.id)))
    if let outcome = move.outcome {
      finish(first.occurrence, outcome: outcome, at: now)
    }
  }

  /// Nil when AlarmKit cannot be asked.
  static func alertingIds() -> Set<UUID>? {
    (try? AlarmManager.shared.alarms).map { alarms in
      Set(alarms.filter { $0.state == .alerting }.map(\.id))
    }
  }

  /// Keeps a ring ahead for a strict alarm just silenced under a medium
  /// challenge.
  static func armBackupRing(for id: UUID) async {
    await rearmRunner.run {
      let all = AlarmRecordStore.loadRecords()
      guard let rung = all.first(where: { $0.id == id }) else { return }
      let records = FajrCascadePolicy.records(all, in: rung.occurrence)
      guard
        let fireAt = RingSessionPolicy.backupRing(
          records, holds: RingSessionStore.holds, now: Date())
      else {
        return
      }
      await apply(RingSessionPolicy.Move(add: [fireAt]), to: rung, records: records)
    }
  }

  @MainActor
  static func sweepExpired(now: Date) {
    // Without knowing what is alerting, expiring could cut a live ring off.
    if let alerting = alertingIds() {
      let members = RingSessionStore.merges.memberKeys
      let expired = RingSessionPolicy.expired(
        AlarmRecordStore.loadRecords().filter { !members.contains($0.occurrence) },
        holds: RingSessionStore.holds, alerting: alerting, now: now)
      for key in expired {
        finish(key, outcome: FinishedAlarmRecord.missed, at: now)
      }
    }
    record(RingSessionStore.merges.expiring(now: now), at: now)
  }

  @MainActor
  private static func finish(_ key: AlarmOccurrenceKey, outcome: String, at: Date) {
    let members = RingSessionStore.merges.finishing(key, outcome: outcome)
    drop(key)
    RingSessionStore.addFinished(key, outcome: outcome, at: at)
    record(members, at: at)
  }

  @MainActor
  private static func record(_ finished: FinishedMembers, at: Date) {
    RingSessionStore.merges = finished.merges
    for item in finished.members {
      drop(item.member.occurrence)
      RingSessionStore.addFinished(item.member.occurrence, outcome: item.outcome, at: at)
    }
  }

  /// Cancels every ring of one occurrence and forgets it.
  @MainActor
  static func drop(_ key: AlarmOccurrenceKey) {
    let records = FajrCascadePolicy.records(AlarmRecordStore.loadRecords(), in: key)
    AlarmKitScheduler.cancel(ids: records.map(\.id))
    AlarmRecordStore.remove(ids: Set(records.map(\.id)))
    AlarmRecordStore.bumpGeneration(of: [key])
    RingSessionStore.setHold(nil, for: key)
    RingSessionStore.setSnooze(nil, for: key)
    PendingTriggerQueue.shared.remove { $0.occurrence == key }
  }
}
#endif
