import Flutter
import Foundation

#if canImport(AlarmKit)
import AlarmKit
#endif

/// Runs operations strictly one after another, in call order.
actor SerialRunner {
  private var tail: Task<Void, Never>?

  func run<T: Sendable>(_ operation: @escaping @MainActor @Sendable () async -> T) async -> T {
    let previous = tail
    let task = Task { @MainActor () -> T in
      await previous?.value
      return await operation()
    }
    tail = Task { _ = await task.value }
    return await task.value
  }
}

private struct AuthorizationDenied: Error {}

private let unsupportedOsError = FlutterError(
  code: "UNSUPPORTED_OS",
  message: "AlarmKit requires iOS 26.0 or newer",
  details: nil
)

extension AlarmKitManager {
  /// Schedule, replace and cancel of dry runs share this queue with the sync, so
  /// two calls in a row never both add the same cascade.
  static let scheduleRunner = SerialRunner()
  /// Re-arms must not wait behind a long sync: a user who just pressed Stop is
  /// waiting for the next ring. They only touch their own occurrence.
  static let rearmRunner = SerialRunner()

  func handleSyncAlarms(_ arguments: Any?, result: @escaping FlutterResult) {
    guard
      let raw = (arguments as? [String: Any])?["alarms"] as? [[String: Any]],
      let desired = Self.parseDesired(raw)
    else {
      result(FlutterError(code: "INVALID_ARGS", message: "alarms list is invalid", details: nil))
      return
    }
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      Task { @MainActor in
        let outcome = await Self.scheduleRunner.run { await Self.performSync(desired) }
        result(outcome)
      }
      return
    }
    #endif
    result(unsupportedOsError)
  }

  func handleScheduleDryRun(_ arguments: Any?, result: @escaping FlutterResult) {
    guard let millis = (arguments as? [String: Any])?["scheduledAtEpochMillis"] as? NSNumber else {
      result(
        FlutterError(code: "INVALID_ARGS", message: "scheduledAtEpochMillis is required", details: nil)
      )
      return
    }
    let date = Date(timeIntervalSince1970: millis.doubleValue / 1000)
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      Task { @MainActor in
        let outcome = await Self.scheduleRunner.run { await Self.performDryRun(at: date) }
        result(outcome)
      }
      return
    }
    #endif
    result(unsupportedOsError)
  }

  func handleCancelDryRun(result: @escaping FlutterResult) {
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      Task { @MainActor in
        await Self.scheduleRunner.run { Self.performCancelDryRun() }
        result(nil)
      }
      return
    }
    #endif
    result(nil)
  }

  /// Ends one occurrence and nothing else. Synchronous on the main actor, so
  /// a challenge that just finished is never queued behind a long sync.
  func handleEndActiveAlarm(_ arguments: Any?, result: @escaping FlutterResult) {
    let args = arguments as? [String: Any]
    let prayer = args?["prayer"] as? String ?? PrayerNames.defaultPrayer
    let rawMillis = (args?["scheduledAtEpochMillis"] as? NSNumber)?.int64Value
    let millis = rawMillis.flatMap { $0 > 0 ? $0 : nil }
    let isDryRun = args?["isDryRun"] as? Bool ?? false
    let endsMemberOnly =
      !isDryRun
      && millis.map {
        RingSessionStore.merges.lead(of: AlarmOccurrenceKey(prayer: prayer, epochMillis: $0)) != nil
      } == true
    // The lead may still be ringing when one of its members ends.
    if !endsMemberOnly {
      stopForegroundAudio()
    }
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      endOccurrences(prayer: prayer, cascadeStartMillis: millis, isDryRun: isDryRun)
    }
    #endif
    result(nil)
  }

  func handleCancelAllAlarms(result: @escaping FlutterResult) {
    stopForegroundAudio()
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      cancelEverything()
    }
    #endif
    result(nil)
  }

  static func parseDesired(_ raw: [[String: Any]]) -> [DesiredAlarm]? {
    var desired: [DesiredAlarm] = []
    for entry in raw {
      guard
        let prayer = entry["prayer"] as? String,
        PrayerNames.isKnown(prayer),
        let millis = entry["scheduledAtEpochMillis"] as? NSNumber
      else {
        return nil
      }
      let rawStrictness = entry["strictness"] as? String ?? PrayerNames.defaultStrictness
      desired.append(
        DesiredAlarm(
          prayer: prayer,
          scheduledAt: Date(timeIntervalSince1970: millis.doubleValue / 1000),
          strictness: PrayerNames.knownStrictness.contains(rawStrictness)
            ? rawStrictness : PrayerNames.defaultStrictness
        )
      )
    }
    return desired
  }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
extension AlarmKitManager {
  private static func flutterError(
    for error: Error,
    scheduledCount: Int,
    requestedCount: Int
  ) -> FlutterError {
    let code: String
    if error is AuthorizationDenied {
      code = "PERMISSION_DENIED"
    } else if AlarmKitScheduler.isMaximumLimitReached(error) {
      code = "MAXIMUM_LIMIT_REACHED"
    } else {
      code = "SCHEDULE_FAILED"
    }
    return FlutterError(
      code: code,
      message: error is AuthorizationDenied
        ? "AlarmKit authorization denied" : error.localizedDescription,
      details: ["scheduledCount": scheduledCount, "requestedCount": requestedCount]
    )
  }

  private static func isAuthorized() async throws -> Bool {
    try await AlarmManager.shared.requestAuthorization() == .authorized
  }

  /// A record whose alarm AlarmKit no longer holds would never ring, and the
  /// diff would call it "already scheduled". Forgetting it makes the diff re-add it.
  private static func forgetUnregisteredRecords(now: Date) {
    guard let registered = try? AlarmManager.shared.alarms else { return }
    let registeredIds = Set(registered.map(\.id))
    let stale = AlarmRecordStore.loadRecords().filter {
      !$0.isDryRun && $0.cascadeStart > now && !registeredIds.contains($0.id)
    }
    if !stale.isEmpty {
      AlarmRecordStore.remove(ids: Set(stale.map(\.id)))
    }
  }

  static var registry: AlarmRegistry {
    AlarmRegistry(
      load: AlarmRecordStore.loadRecords,
      append: AlarmRecordStore.append,
      remove: AlarmRecordStore.remove(ids:),
      schedule: AlarmKitScheduler.schedule,
      cancel: AlarmKitScheduler.cancel(ids:),
      generation: { AlarmRecordStore.globalGeneration },
      isLimitError: AlarmKitScheduler.isMaximumLimitReached,
      now: Date.init,
      isAbsorbed: { RingSessionStore.merges.memberKeys.contains($0) }
    )
  }

  @MainActor
  static func performSync(_ desired: [DesiredAlarm]) async -> Any? {
    let requested = desired.count
    AlarmKitScheduler.cancelLegacyCascade()
    // Before old records are forgotten: an unanswered alarm is recorded as missed.
    sweepExpired(now: Date())
    AlarmRecordStore.saveRecords(
      FajrCascadePolicy.liveRecords(AlarmRecordStore.loadRecords(), now: Date())
    )
    forgetUnregisteredRecords(now: Date())

    var registry = Self.registry
    let toAdd = AlarmSyncPlanner.plan(desired: desired, registered: registry.load(), now: Date()).toAdd
    if !toAdd.isEmpty {
      // Without authorization nothing can be added, but unwanted alarms still go.
      do {
        if try await !isAuthorized() {
          registry.schedule = { _ in throw AuthorizationDenied() }
        }
      } catch {
        registry.schedule = { _ in throw error }
      }
    }

    let result = await AlarmSyncExecutor.sync(desired, registry)
    if let error = result.error {
      return flutterError(for: error, scheduledCount: result.added, requestedCount: requested)
    }
    return [
      "requested": requested, "scheduled": result.added, "kept": result.kept,
      "removed": result.removed,
    ]
  }

  @MainActor
  static func performDryRun(at date: Date) async -> Any? {
    guard date > Date() else {
      return FlutterError(code: "INVALID_ARGS", message: "dry run time is in the past", details: nil)
    }
    do {
      guard try await isAuthorized() else {
        return FlutterError(
          code: "PERMISSION_DENIED",
          message: "AlarmKit authorization denied",
          details: nil
        )
      }
    } catch {
      return flutterError(for: error, scheduledCount: 0, requestedCount: 1)
    }
    let generation = AlarmRecordStore.globalGeneration
    AlarmKitScheduler.cancelLegacyCascade()
    removeDryRuns()
    let cascade = FajrCascadePolicy.cascade(
      start: date,
      prayer: PrayerNames.defaultPrayer,
      strictness: PrayerNames.defaultStrictness,
      isDryRun: true
    )
    do {
      for record in cascade where record.fireAt > Date() {
        _ = try await AlarmSyncExecutor.register(record, registry) {
          AlarmRecordStore.globalGeneration == generation
        }
      }
      return nil
    } catch {
      return flutterError(for: error, scheduledCount: 0, requestedCount: 1)
    }
  }

  @MainActor
  static func performCancelDryRun() {
    removeDryRuns()
  }

  @MainActor
  private static func removeDryRuns() {
    AlarmRecordStore.bumpGeneration(of: AlarmSyncExecutor.discardDryRuns(registry))
    PendingTriggerQueue.shared.remove(where: \.isDryRun)
  }

  fileprivate func endOccurrences(prayer: String, cascadeStartMillis: Int64?, isDryRun: Bool) {
    let targets = FajrCascadePolicy.recordsToEnd(
      AlarmRecordStore.loadRecords(),
      prayer: prayer,
      cascadeStartMillis: cascadeStartMillis,
      isDryRun: isDryRun,
      now: Date()
    )
    AlarmKitScheduler.cancel(ids: targets.map(\.id))
    AlarmRecordStore.remove(ids: Set(targets.map(\.id)))
    handledAlertingAlarmIds.subtract(targets.map(\.id))

    var ended = Set(targets.map(\.occurrence))
    if let cascadeStartMillis {
      ended.insert(AlarmOccurrenceKey(prayer: prayer, epochMillis: cascadeStartMillis))
    }
    AlarmRecordStore.bumpGeneration(of: ended)
    for key in ended { RingSessionStore.setSnooze(nil, for: key) }
    if !isDryRun {
      RingSessionStore.merges = RingSessionStore.merges.ending(
        ended, everyMemberOf: cascadeStartMillis == nil ? prayer : nil)
    }

    PendingTriggerQueue.shared.remove { trigger in
      trigger.prayer == prayer && trigger.isDryRun == isDryRun
        && (cascadeStartMillis == nil
          || trigger.scheduledAtEpochMillis == cascadeStartMillis
          || trigger.scheduledAtEpochMillis == 0)
    }
  }

  fileprivate func cancelEverything() {
    AlarmRecordStore.bumpGlobalGeneration()
    let stored = AlarmRecordStore.loadRecords()
    AlarmRecordStore.clearRecords()
    RingSessionStore.clearSnoozes()
    RingSessionStore.merges = MergeGroups()
    AlarmKitScheduler.cancel(ids: stored.map(\.id))
    AlarmKitScheduler.cancelLegacyCascade()
    AlarmKitScheduler.cancel(ids: ((try? AlarmManager.shared.alarms) ?? []).map(\.id))
    PendingTriggerQueue.shared.clear()
    handledAlertingAlarmIds.removeAll()
  }

  @MainActor
  static func rearmIfCascadeActive(_ occurrence: AlarmOccurrenceRef) async {
    await rearmRunner.run { await performRearm(occurrence) }
  }

  @MainActor
  private static func performRearm(_ occurrence: AlarmOccurrenceRef) async {
    let now = Date()
    let records = FajrCascadePolicy.liveRecords(AlarmRecordStore.loadRecords(), now: now)
    guard
      let record = FajrCascadePolicy.rearmRecord(
        records,
        prayer: occurrence.prayer,
        cascadeStart: occurrence.cascadeStart,
        now: now
      ),
      !RingSessionStore.merges.memberKeys.contains(record.occurrence)
    else {
      return
    }
    let globalGeneration = AlarmRecordStore.globalGeneration
    let occurrenceGeneration = AlarmRecordStore.generation(of: record.occurrence)
    do {
      // Completion or override may end this occurrence during the await.
      _ = try await AlarmSyncExecutor.register(record, registry) {
        AlarmRecordStore.globalGeneration == globalGeneration
          && AlarmRecordStore.generation(of: record.occurrence) == occurrenceGeneration
      }
    } catch {
      NSLog("Prayer alarm re-arm failed: \(error.localizedDescription)")
    }
  }
}
#endif

extension AlarmKitManager {
  @MainActor
  static func enqueueTrigger(for ringing: AlarmOccurrenceRef) {
    let occurrence = leadOccurrence(of: ringing)
    let now = Date()
    let records = AlarmRecordStore.loadRecords()
    let record: FajrAlarmRecord?
    if let start = occurrence.cascadeStart {
      let key = AlarmOccurrenceKey(prayer: occurrence.prayer, cascadeStart: start)
      record = records.first { $0.occurrence == key }
    } else {
      record = FajrCascadePolicy.ringingRecord(records, prayer: occurrence.prayer, now: now)
    }
    if let record {
      PendingTriggerQueue.shared.enqueue(RingSessionStore.trigger(for: record, now: now))
      return
    }
    PendingTriggerQueue.shared.enqueue(
      PendingTrigger(
        prayer: occurrence.prayer,
        scheduledAtEpochMillis: occurrence.cascadeStart.map {
          AlarmOccurrenceKey(prayer: occurrence.prayer, cascadeStart: $0).epochMillis
        } ?? 0,
        strictness: PrayerNames.defaultStrictness,
        isDryRun: false,
        snoozeUsed: false
      )
    )
  }

  /// A merged member's alarm opens its lead's challenge.
  private static func leadOccurrence(of occurrence: AlarmOccurrenceRef) -> AlarmOccurrenceRef {
    guard
      let start = occurrence.cascadeStart,
      let lead = RingSessionStore.merges.lead(
        of: AlarmOccurrenceKey(prayer: occurrence.prayer, cascadeStart: start))
    else {
      return occurrence
    }
    return AlarmOccurrenceRef(
      prayer: lead.prayer, cascadeStartEpoch: Double(lead.epochMillis) / 1000)
  }
}
