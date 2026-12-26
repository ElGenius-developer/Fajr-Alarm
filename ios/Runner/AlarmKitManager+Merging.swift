import Flutter
import Foundation

#if canImport(AlarmKit)
import AlarmKit
#endif

extension AlarmKitManager {
  func handleAbsorbAlarm(_ arguments: Any?, result: @escaping FlutterResult) {
    let args = arguments as? [String: Any] ?? [:]
    guard
      let member = MergedMember(dictionary: args),
      let leadPrayer = args["leadPrayer"] as? String,
      let leadMillis = (args["leadScheduledAtEpochMillis"] as? NSNumber)?.int64Value
    else {
      result(
        FlutterError(
          code: "INVALID_ARGS", message: "the member and lead occurrences are required",
          details: nil))
      return
    }
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      let lead = AlarmOccurrenceKey(prayer: leadPrayer, epochMillis: leadMillis)
      Task { @MainActor in
        await Self.rearmRunner.run { await Self.absorb(member, into: lead) }
        result(nil)
      }
      return
    }
    #endif
    result(nil)
  }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
extension AlarmKitManager {
  /// Only call inside `rearmRunner`.
  @MainActor
  private static func absorb(_ member: MergedMember, into lead: AlarmOccurrenceKey) async {
    let now = Date()
    let records = AlarmRecordStore.loadRecords()
    let merges = RingSessionStore.merges
    let alerting = alertingIds()
    let due = RingSessionPolicy.dueKeys(
      records, holds: RingSessionStore.holds, snoozes: RingSessionStore.snoozes, merges: merges,
      alerting: alerting ?? [], now: now)
    switch MergePolicy.absorb(
      member, into: lead, records: records, merges: merges, due: due, now: now)
    {
    case .ignore:
      return
    case .cancelMember:
      let key = member.occurrence
      // When AlarmKit cannot say, the member counts as sounding: ring too much.
      let context = MergeContext(
        isNewMember: merges.lead(of: key) != lead, held: isHeld(lead),
        alerting: alerting ?? Set(FajrCascadePolicy.records(records, in: key).map(\.id)))
      _ = await MergeExecutor.absorb(
        key, into: lead, context, registry,
        stillWanted: unchanged([lead, key]), commit: { commit(member, into: lead) })
    case .handOver:
      let members = merges.members(of: member.occurrence)
      guard let newLead = members.first(where: { $0.occurrence == lead }) else { return }
      await handOver(member, to: newLead)
    }
  }

  /// Saved before the rings are cancelled, so a death in between cannot lose
  /// the member.
  @MainActor
  private static func commit(_ member: MergedMember, into lead: AlarmOccurrenceKey) {
    RingSessionStore.merges = RingSessionStore.merges.merging(member, into: lead)
    drop(member.occurrence)
  }

  @MainActor
  private static func handOver(_ old: MergedMember, to lead: MergedMember) async {
    let records = FajrCascadePolicy.records(AlarmRecordStore.loadRecords(), in: old.occurrence)
    let moved = MergePolicy.handOver(
      records, to: lead, alerting: alertingIds() ?? Set(records.map(\.id)),
      held: isHeld(old.occurrence), now: Date())
    let stillWanted = unchanged([old.occurrence, lead.occurrence])
    guard
      !moved.isEmpty,
      await AlarmSyncExecutor.registerAll(moved, registry, stillWanted: stillWanted)
    else {
      return
    }
    var wasPending = false
    PendingTriggerQueue.shared.remove { trigger in
      let isOld = trigger.occurrence == old.occurrence
      wasPending = wasPending || isOld
      return isOld
    }
    let oldKey = old.occurrence.storageKey
    RingSessionStore.setHold(RingSessionStore.holds[oldKey], for: lead.occurrence)
    RingSessionStore.setSnooze(RingSessionStore.snoozes[oldKey], for: lead.occurrence)
    commit(old, into: lead.occurrence)
    if wasPending, let record = moved.first {
      PendingTriggerQueue.shared.enqueue(RingSessionStore.trigger(for: record, now: Date()))
    }
  }

  private static func isHeld(_ key: AlarmOccurrenceKey) -> Bool {
    (RingSessionStore.holds[key.storageKey] ?? .distantPast) > Date()
  }

  /// False once any of these occurrences ended, or everything was cancelled.
  private static func unchanged(_ keys: [AlarmOccurrenceKey]) -> () -> Bool {
    let globalGeneration = AlarmRecordStore.globalGeneration
    let generations = keys.map(AlarmRecordStore.generation(of:))
    return {
      AlarmRecordStore.globalGeneration == globalGeneration
        && keys.map(AlarmRecordStore.generation(of:)) == generations
    }
  }
}
#endif
