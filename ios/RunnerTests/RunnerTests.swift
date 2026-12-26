import XCTest

@testable import Runner

final class FajrCascadePolicyTests: XCTestCase {
  private let fajr = Date(timeIntervalSince1970: 1_800_000_000)

  private func cascade(start: Date, isDryRun: Bool = false, offsets: [TimeInterval]) -> [FajrAlarmRecord] {
    offsets.map {
      FajrAlarmRecord(id: UUID(), fireAt: start.addingTimeInterval($0), cascadeStart: start, isDryRun: isDryRun)
    }
  }

  func testOpeningAppAfterFajrDoesNotReplaceTodaysRingingCascade() {
    let today = cascade(start: fajr, offsets: [0, 300, 360, 420])
    let now = fajr.addingTimeInterval(120)

    let replaced = FajrCascadePolicy.recordsToReplace(today, isDryRun: false, now: now)

    XCTAssertTrue(replaced.isEmpty)
  }

  func testReschedulingBeforeFajrReplacesTheNotYetStartedCascade() {
    let upcoming = cascade(start: fajr, offsets: [0, 300])
    let now = fajr.addingTimeInterval(-600)

    let replaced = FajrCascadePolicy.recordsToReplace(upcoming, isDryRun: false, now: now)

    XCTAssertEqual(replaced, upcoming)
  }

  func testRealRescheduleLeavesAPendingDryRunAlone() {
    let dryRun = cascade(start: fajr, isDryRun: true, offsets: [0])
    let now = fajr.addingTimeInterval(-5)

    let replaced = FajrCascadePolicy.recordsToReplace(dryRun, isDryRun: false, now: now)

    XCTAssertTrue(replaced.isEmpty)
  }

  func testStopAfterCascadeEndsRearmsOneMinuteLater() {
    let today = cascade(start: fajr, offsets: [0, 300, 900])
    let now = fajr.addingTimeInterval(1_200)

    let rearm = FajrCascadePolicy.rearmRecord(today, now: now)

    XCTAssertEqual(rearm?.fireAt, now.addingTimeInterval(60))
    XCTAssertEqual(rearm?.cascadeStart, fajr)
  }

  func testStopDuringCascadeDoesNotStackAnExtraAlarm() {
    let today = cascade(start: fajr, offsets: [0, 300, 360])
    let now = fajr.addingTimeInterval(310)

    XCTAssertNil(FajrCascadePolicy.rearmRecord(today, now: now))
  }

  func testStopWithNoStartedCascadeDoesNotRearm() {
    let tomorrow = cascade(start: fajr, offsets: [0])
    let now = fajr.addingTimeInterval(-3_600)

    XCTAssertNil(FajrCascadePolicy.rearmRecord(tomorrow, now: now))
  }

  func testDryRunRingingAfterARealRescheduleIsStillReportedAsDryRun() {
    let dryRunStart = fajr.addingTimeInterval(-86_400)
    let records =
      cascade(start: dryRunStart, isDryRun: true, offsets: [0])
      + cascade(start: fajr, offsets: [0, 300])
    let now = dryRunStart.addingTimeInterval(5)

    XCTAssertEqual(FajrCascadePolicy.ringingIsDryRun(records, now: now), true)
  }
}

final class PerOccurrenceScopingTests: XCTestCase {
  private let fajr = Date(timeIntervalSince1970: 1_800_000_000)
  private lazy var dhuhr = fajr.addingTimeInterval(7 * 3_600)

  private func cascade(_ prayer: String, start: Date, offsets: [TimeInterval]) -> [FajrAlarmRecord] {
    offsets.map {
      FajrAlarmRecord(
        id: UUID(), fireAt: start.addingTimeInterval($0), cascadeStart: start,
        isDryRun: false, prayer: prayer)
    }
  }

  func testRingingDhuhrDoesNotStopFajrRearm() {
    let records = cascade("fajr", start: fajr, offsets: [0, 300])
      + cascade("dhuhr", start: dhuhr, offsets: [0, 300, 360])
    let now = dhuhr.addingTimeInterval(310)

    let rearm = FajrCascadePolicy.rearmRecord(
      records, prayer: "fajr", cascadeStart: fajr, now: now)

    XCTAssertEqual(rearm?.prayer, "fajr")
    XCTAssertEqual(rearm?.cascadeStart, fajr)
  }

  func testRearmAfterStopAppliesToTheOccurrenceThatRang() {
    let records = cascade("fajr", start: fajr, offsets: [0, 300, 900])
      + cascade("dhuhr", start: dhuhr, offsets: [0, 300])
    let now = dhuhr.addingTimeInterval(1_000)

    let rearm = FajrCascadePolicy.rearmRecord(
      records, prayer: "dhuhr", cascadeStart: dhuhr, now: now)

    XCTAssertEqual(rearm?.prayer, "dhuhr")
    XCTAssertEqual(rearm?.cascadeStart, dhuhr)
  }

  func testRearmKeepsStrictnessOfItsOccurrence() {
    let records = cascade("dhuhr", start: dhuhr, offsets: [0]).map {
      FajrAlarmRecord(
        id: $0.id, fireAt: $0.fireAt, cascadeStart: $0.cascadeStart,
        isDryRun: false, prayer: "dhuhr", strictness: "light")
    }

    let rearm = FajrCascadePolicy.rearmRecord(
      records, prayer: "dhuhr", cascadeStart: dhuhr, now: dhuhr.addingTimeInterval(1_000))

    XCTAssertEqual(rearm?.strictness, "light")
  }

  func testReplacingFajrNeverReplacesDhuhr() {
    let records = cascade("dhuhr", start: dhuhr, offsets: [0, 300])

    let replaced = FajrCascadePolicy.recordsToReplace(
      records, prayer: "fajr", isDryRun: false, now: fajr)

    XCTAssertTrue(replaced.isEmpty)
  }

  func testRingingLookupIsLimitedToTheAskedPrayer() {
    let records = cascade("fajr", start: fajr, offsets: [0])
      + cascade("dhuhr", start: dhuhr, offsets: [0])
    let now = dhuhr.addingTimeInterval(5)

    XCTAssertEqual(
      FajrCascadePolicy.ringingRecord(records, prayer: "fajr", now: now)?.prayer, "fajr")
  }

  func testEndingDhuhrLeavesFajrAndFutureOccurrencesAlone() {
    let fajrRecords = cascade("fajr", start: fajr, offsets: [0, 300])
    let dhuhrRecords = cascade("dhuhr", start: dhuhr, offsets: [0, 300])
    let tomorrow = cascade("dhuhr", start: dhuhr.addingTimeInterval(86_400), offsets: [0])
    let now = dhuhr.addingTimeInterval(10)

    let ended = FajrCascadePolicy.recordsToEnd(
      fajrRecords + dhuhrRecords + tomorrow, prayer: "dhuhr",
      cascadeStartMillis: nil, isDryRun: false, now: now)

    XCTAssertEqual(ended, dhuhrRecords)
  }
}

final class FajrAlarmRecordDecodingTests: XCTestCase {
  func testRecordStoredByV1DecodesAsFajrStrict() {
    let v1: [String: Any] = [
      "id": UUID().uuidString, "fireAt": 1_800_000_000.0,
      "cascadeStart": 1_800_000_000.0, "isDryRun": false,
    ]

    let record = FajrAlarmRecord(dictionary: v1)

    XCTAssertEqual(record?.prayer, "fajr")
    XCTAssertEqual(record?.strictness, "strict")
  }

  func testRecordRoundTripsPrayerAndStrictness() {
    let record = FajrAlarmRecord(
      id: UUID(), fireAt: Date(timeIntervalSince1970: 1_800_000_000),
      cascadeStart: Date(timeIntervalSince1970: 1_800_000_000), isDryRun: false,
      prayer: "isha", strictness: "light")

    XCTAssertEqual(FajrAlarmRecord(dictionary: record.dictionary), record)
  }
}

final class AlarmSyncPlannerTests: XCTestCase {
  private let now = Date(timeIntervalSince1970: 1_800_000_000)

  private func at(_ hours: Double) -> Date { now.addingTimeInterval(hours * 3_600) }

  private func registered(
    _ prayer: String, _ start: Date, strictness: String = "strict", isDryRun: Bool = false,
    offsets: [TimeInterval] = FajrCascadePolicy.cascadeOffsetsSeconds
  ) -> [FajrAlarmRecord] {
    FajrCascadePolicy.cascade(start: start, prayer: prayer, strictness: strictness, isDryRun: isDryRun)
      .filter { offsets.contains($0.fireAt.timeIntervalSince(start)) }
  }

  private func want(_ prayer: String, _ start: Date, strictness: String = "strict") -> DesiredAlarm {
    DesiredAlarm(prayer: prayer, scheduledAt: start, strictness: strictness)
  }

  func testIdenticalRegisteredOccurrenceIsKeptWithoutRescheduling() {
    let plan = AlarmSyncPlanner.plan(
      desired: [want("fajr", at(5))], registered: registered("fajr", at(5)), now: now)

    XCTAssertTrue(plan.toAdd.isEmpty)
    XCTAssertTrue(plan.recordIdsToRemove.isEmpty)
    XCTAssertEqual(plan.keptCount, 1)
  }

  func testMissingOccurrencesAreAddedNearestFirst() {
    let plan = AlarmSyncPlanner.plan(
      desired: [want("isha", at(30)), want("fajr", at(5)), want("dhuhr", at(12))],
      registered: [], now: now)

    XCTAssertEqual(plan.toAdd.map(\.prayer), ["fajr", "dhuhr", "isha"])
  }

  func testPastTimesAreSkippedNotAdded() {
    let plan = AlarmSyncPlanner.plan(
      desired: [want("fajr", at(-1)), want("dhuhr", now)], registered: [], now: now)

    XCTAssertTrue(plan.toAdd.isEmpty)
    XCTAssertEqual(plan.skippedPastCount, 2)
  }

  func testUnwantedNotYetStartedOccurrenceIsRemoved() {
    let old = registered("asr", at(8))

    let plan = AlarmSyncPlanner.plan(desired: [], registered: old, now: now)

    XCTAssertEqual(Set(plan.recordIdsToRemove), Set(old.map(\.id)))
  }

  func testStartedCascadeIsNeverRemoved() {
    let started = registered("fajr", at(-0.1))

    let plan = AlarmSyncPlanner.plan(desired: [], registered: started, now: now)

    XCTAssertTrue(plan.recordIdsToRemove.isEmpty)
  }

  func testPendingDryRunIsNeverRemoved() {
    let dryRun = registered("fajr", at(2), isDryRun: true)

    let plan = AlarmSyncPlanner.plan(desired: [], registered: dryRun, now: now)

    XCTAssertTrue(plan.recordIdsToRemove.isEmpty)
  }

  func testStrictnessChangeReplacesOnlyThatOccurrence() {
    let fajr = registered("fajr", at(5), strictness: "strict")
    let dhuhr = registered("dhuhr", at(12))

    let plan = AlarmSyncPlanner.plan(
      desired: [want("fajr", at(5), strictness: "light"), want("dhuhr", at(12))],
      registered: fajr + dhuhr, now: now)

    XCTAssertEqual(plan.toAdd.map(\.strictness), ["light"])
    XCTAssertEqual(Set(plan.recordIdsToRemove), Set(fajr.map(\.id)))
    XCTAssertEqual(plan.keptCount, 1)
  }

  func testHalfRegisteredCascadeIsToppedUpNotTrusted() {
    let partial = registered("fajr", at(5), offsets: [0, 300])

    let plan = AlarmSyncPlanner.plan(
      desired: [want("fajr", at(5))], registered: partial, now: now)

    XCTAssertEqual(plan.toAdd.count, 1)
    XCTAssertEqual(plan.keptCount, 0)
    XCTAssertTrue(plan.recordIdsToRemove.isEmpty)
  }

  func testV1FajrRecordsCountAsIdenticalFajrStrict() {
    let v1 = registered("fajr", at(5)).compactMap { FajrAlarmRecord(dictionary: [
      "id": $0.id.uuidString, "fireAt": $0.fireAt.timeIntervalSince1970,
      "cascadeStart": $0.cascadeStart.timeIntervalSince1970, "isDryRun": false,
    ]) }

    let plan = AlarmSyncPlanner.plan(desired: [want("fajr", at(5))], registered: v1, now: now)

    XCTAssertTrue(plan.toAdd.isEmpty)
    XCTAssertEqual(plan.keptCount, 1)
  }
}

final class PendingTriggerQueueTests: XCTestCase {
  private var defaults: UserDefaults!

  override func setUp() {
    super.setUp()
    defaults = UserDefaults(suiteName: "PendingTriggerQueueTests-\(UUID().uuidString)")
  }

  private let now = Date(timeIntervalSince1970: 1_800_000_000)

  private func trigger(_ prayer: String, millis: Int64) -> PendingTrigger {
    PendingTrigger(
      prayer: prayer, scheduledAtEpochMillis: millis, strictness: "strict",
      isDryRun: false, snoozeUsed: false)
  }

  private func startedAgo(_ seconds: TimeInterval) -> Int64 {
    Int64(now.addingTimeInterval(-seconds).timeIntervalSince1970 * 1000)
  }

  func testTheNewestStartedTriggerComesOutFirst() {
    let queue = PendingTriggerQueue(defaults: defaults)
    queue.enqueue(trigger("fajr", millis: startedAgo(3_600)))
    queue.enqueue(trigger("dhuhr", millis: startedAgo(60)))

    XCTAssertEqual(queue.dequeue(now: now)?.prayer, "dhuhr")
    XCTAssertEqual(queue.dequeue(now: now)?.prayer, "fajr")
    XCTAssertNil(queue.dequeue(now: now))
  }

  func testTriggersOlderThanTheRecordLifetimeAreDropped() {
    let queue = PendingTriggerQueue(defaults: defaults)
    queue.enqueue(trigger("fajr", millis: startedAgo(FajrCascadePolicy.recordLifetime + 1)))

    XCTAssertNil(queue.dequeue(now: now))
    XCTAssertTrue(queue.isEmpty)
  }

  func testATriggerWithUnknownStartNeverExpires() {
    let queue = PendingTriggerQueue(defaults: defaults)
    queue.enqueue(trigger("fajr", millis: 0))

    XCTAssertEqual(queue.dequeue(now: now)?.prayer, "fajr")
  }

  func testSameOccurrenceIsQueuedOnlyOnce() {
    let queue = PendingTriggerQueue(defaults: defaults)
    queue.enqueue(trigger("fajr", millis: startedAgo(60)))
    queue.enqueue(trigger("fajr", millis: startedAgo(60)))

    XCTAssertNotNil(queue.dequeue(now: now))
    XCTAssertNil(queue.dequeue(now: now))
  }

  func testOldSingleDictionaryIsReadAsFajrStrictAndMigrated() {
    defaults.set(["isDryRun": true], forKey: PendingTriggerQueue.queueKey)
    let queue = PendingTriggerQueue(defaults: defaults)

    let first = queue.dequeue()

    XCTAssertEqual(first?.prayer, "fajr")
    XCTAssertEqual(first?.strictness, "strict")
    XCTAssertEqual(first?.isDryRun, true)
    XCTAssertNil(queue.dequeue())
  }

  func testOldBooleanFlagBecomesAFajrTriggerOnce() {
    defaults.set(true, forKey: PendingTriggerQueue.legacyFlagKey)
    let queue = PendingTriggerQueue(defaults: defaults)

    XCTAssertEqual(queue.dequeue()?.prayer, "fajr")
    XCTAssertNil(queue.dequeue())
  }

  func testPayloadCarriesTheContractKeys() {
    let payload = trigger("asr", millis: 42).payload

    XCTAssertEqual(
      Set(payload.keys),
      ["isDryRun", "snoozeUsed", "prayer", "scheduledAtEpochMillis", "strictness"])
  }
}

final class PrayerNamesTests: XCTestCase {
  func testArabicNamesAreFormal() {
    XCTAssertEqual(
      ["fajr", "dhuhr", "asr", "maghrib", "isha", "jumuah"].map {
        PrayerNames.displayName($0, arabic: true)
      },
      ["الفجر", "الظهر", "العصر", "المغرب", "العشاء", "الجمعة"])
  }

  func testEnglishTitleNamesThePrayer() {
    XCTAssertEqual(
      PrayerNames.alarmTitle(prayer: "maghrib", isDryRun: false, arabic: false),
      "Maghrib Prayer Alarm")
  }

  func testArabicDryRunTitleKeepsV1FajrWording() {
    XCTAssertEqual(
      PrayerNames.alarmTitle(prayer: "fajr", isDryRun: true, arabic: true),
      "منبه الفجر التجريبي")
  }
}

private struct LimitReached: Error {}
private struct ScheduleBroke: Error {}

/// Stands in for AlarmKit and the record store.
final class FakeRegistry {
  var records: [FajrAlarmRecord] = []
  var alarms: Set<UUID> = []
  var capacity = Int.max
  var failure: Error?
  var generation = 0
  var onSchedule: (() -> Void)?
  private(set) var recordedBeforeScheduling = true
  let now = Date(timeIntervalSince1970: 1_800_000_000)

  var registry: AlarmRegistry {
    AlarmRegistry(
      load: { self.records },
      append: { self.records.append($0) },
      remove: { ids in self.records.removeAll { ids.contains($0.id) } },
      schedule: { record in
        if !self.records.contains(where: { $0.id == record.id }) {
          self.recordedBeforeScheduling = false
        }
        if let failure = self.failure { throw failure }
        if self.alarms.count >= self.capacity { throw LimitReached() }
        self.alarms.insert(record.id)
        self.onSchedule?()
      },
      cancel: { ids in self.alarms.subtract(ids) },
      generation: { self.generation },
      isLimitError: { $0 is LimitReached },
      now: { self.now }
    )
  }

  func seed(_ prayer: String, hoursAhead: Double, isDryRun: Bool = false) {
    let cascade = FajrCascadePolicy.cascade(
      start: now.addingTimeInterval(hoursAhead * 3_600), prayer: prayer,
      strictness: "strict", isDryRun: isDryRun)
    records += cascade
    alarms.formUnion(cascade.map(\.id))
  }

  func want(_ prayer: String, hoursAhead: Double) -> DesiredAlarm {
    DesiredAlarm(
      prayer: prayer, scheduledAt: now.addingTimeInterval(hoursAhead * 3_600),
      strictness: "strict")
  }

  func prayers() -> Set<String> { Set(records.map(\.prayer)) }
}

@MainActor
final class AlarmSyncExecutorTests: XCTestCase {
  private let cascadeSize = FajrCascadePolicy.cascadeOffsetsSeconds.count

  func testEveryAlarmHasARecordBeforeItIsScheduled() async {
    let fake = FakeRegistry()

    _ = await AlarmSyncExecutor.sync([fake.want("fajr", hoursAhead: 5)], fake.registry)

    XCTAssertTrue(fake.recordedBeforeScheduling)
    XCTAssertEqual(Set(fake.records.map(\.id)), fake.alarms)
  }

  func testARefusedAlarmLeavesNoRecordBehind() async {
    let fake = FakeRegistry()
    fake.failure = ScheduleBroke()

    _ = await AlarmSyncExecutor.sync([fake.want("fajr", hoursAhead: 5)], fake.registry)

    XCTAssertTrue(fake.records.isEmpty)
  }

  func testAResetDuringSchedulingUndoesTheAlarm() async {
    let fake = FakeRegistry()
    fake.onSchedule = { fake.generation += 1 }

    let outcome = await AlarmSyncExecutor.sync([fake.want("fajr", hoursAhead: 5)], fake.registry)

    XCTAssertTrue(fake.alarms.isEmpty)
    XCTAssertTrue(fake.records.isEmpty)
    XCTAssertNil(outcome.error)
  }

  func testADisabledPrayerIsRemovedEvenWhenAddingFails() async {
    let fake = FakeRegistry()
    fake.seed("asr", hoursAhead: 8)
    fake.failure = ScheduleBroke()

    let outcome = await AlarmSyncExecutor.sync([fake.want("fajr", hoursAhead: 5)], fake.registry)

    XCTAssertNotNil(outcome.error)
    XCTAssertTrue(fake.records.isEmpty)
    XCTAssertTrue(fake.alarms.isEmpty)
  }

  func testAFailedAddKeepsAnAlarmThatIsStillWanted() async {
    let fake = FakeRegistry()
    fake.seed("asr", hoursAhead: 8)
    fake.failure = ScheduleBroke()

    _ = await AlarmSyncExecutor.sync(
      [fake.want("fajr", hoursAhead: 5), fake.want("asr", hoursAhead: 8)], fake.registry)

    XCTAssertEqual(fake.records.count, cascadeSize)
  }

  func testTheLimitIsHealedByFreeingUnwantedAlarmsAndRetryingOnce() async {
    let fake = FakeRegistry()
    fake.seed("asr", hoursAhead: 8)
    fake.capacity = cascadeSize + 3

    let outcome = await AlarmSyncExecutor.sync([fake.want("fajr", hoursAhead: 5)], fake.registry)

    XCTAssertNil(outcome.error)
    XCTAssertEqual(fake.prayers(), ["fajr"])
    XCTAssertEqual(fake.records.count, cascadeSize)
    XCTAssertEqual(Set(fake.records.map(\.fireAt)).count, cascadeSize)
  }

  func testAPartlyAddedCascadeIsCompletedWithoutDuplicateRings() async {
    let fake = FakeRegistry()
    fake.capacity = 3
    _ = await AlarmSyncExecutor.sync([fake.want("fajr", hoursAhead: 5)], fake.registry)
    fake.capacity = Int.max

    _ = await AlarmSyncExecutor.sync([fake.want("fajr", hoursAhead: 5)], fake.registry)

    XCTAssertEqual(fake.records.count, cascadeSize)
    XCTAssertEqual(Set(fake.records.map(\.fireAt)).count, cascadeSize)
  }

  func testAReSyncNeverRegistersAnAbsorbedOccurrenceAgain() async {
    let fake = FakeRegistry()
    let dhuhr = fake.want("dhuhr", hoursAhead: 5)
    var registry = fake.registry
    registry.isAbsorbed = { $0 == dhuhr.occurrence }

    let outcome = await AlarmSyncExecutor.sync(
      [dhuhr, fake.want("asr", hoursAhead: 8)], registry)

    XCTAssertEqual(fake.prayers(), ["asr"])
    XCTAssertEqual(outcome.added, 1)
  }

  func testAnOccurrenceAbsorbedWhileItIsBeingAddedKeepsNoRing() async {
    let fake = FakeRegistry()
    var absorbed = false
    fake.onSchedule = { absorbed = true }
    var registry = fake.registry
    registry.isAbsorbed = { _ in absorbed }

    _ = await AlarmSyncExecutor.sync([fake.want("fajr", hoursAhead: 5)], registry)

    XCTAssertTrue(fake.alarms.isEmpty)
    XCTAssertTrue(fake.records.isEmpty)
  }

  func testCancellingTheDryRunAlsoEndsOneThatStarted() {
    let fake = FakeRegistry()
    fake.seed("fajr", hoursAhead: -0.01, isDryRun: true)
    fake.seed("fajr", hoursAhead: 5)

    let ended = AlarmSyncExecutor.discardDryRuns(fake.registry)

    XCTAssertEqual(ended.count, 1)
    XCTAssertFalse(fake.records.contains { $0.isDryRun })
    XCTAssertEqual(fake.alarms.count, cascadeSize)
  }
}

final class GenerationPruningTests: XCTestCase {
  func testOnlyGenerationsOfExpiredOccurrencesAreDropped() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let recent = AlarmOccurrenceKey(prayer: "fajr", cascadeStart: now.addingTimeInterval(-60))
    let old = AlarmOccurrenceKey(
      prayer: "asr",
      cascadeStart: now.addingTimeInterval(-FajrCascadePolicy.recordLifetime - 1))

    let live = FajrCascadePolicy.liveGenerations(
      [recent.storageKey: 2, old.storageKey: 1], now: now)

    XCTAssertEqual(live, [recent.storageKey: 2])
  }
}

final class RingSessionPolicyTests: XCTestCase {
  private let start = Date(timeIntervalSince1970: 1_800_000_000)

  private func at(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }

  private func cascade(_ strictness: String, prayer: String = "asr") -> [FajrAlarmRecord] {
    FajrCascadePolicy.cascade(
      start: start, prayer: prayer, strictness: strictness, isDryRun: false)
  }

  func testMediumIsThreeRingsFiveMinutesApartAndLightIsOne() {
    XCTAssertEqual(cascade("medium").map(\.fireAt), [at(0), at(5), at(10)])
    XCTAssertEqual(cascade("light").map(\.fireAt), [at(0)])
  }

  func testOpeningTheChallengeMovesTheRemainingRingsInsteadOfDroppingThem() {
    let move = RingSessionPolicy.postpone(cascade("medium"), now: at(2))

    XCTAssertEqual(move.add, [at(7), at(12)])
  }

  func testLeavingTheChallengeAfterTheThirdRingIsMissed() {
    let move = RingSessionPolicy.leaveChallenge(cascade("medium"), now: at(11))

    XCTAssertEqual(move.outcome, "missed")
    XCTAssertTrue(move.add.isEmpty)
  }

  func testStopSilencesOnlyTheCurrentMediumRing() {
    let records = cascade("medium")

    let move = RingSessionPolicy.stop(records, strictness: "medium", now: at(1))

    XCTAssertEqual(move.cancel, [records[0].id])
    XCTAssertNil(move.outcome)
  }

  func testStopEndsALightAlarm() {
    let move = RingSessionPolicy.stop(cascade("light"), strictness: "light", now: at(1))

    XCTAssertEqual(move.outcome, "stopped")
  }

  func testLightSnoozeSchedulesOneAlarmFiveMinutesLater() {
    let move = RingSessionPolicy.snooze(cascade("light"), strictness: "light", now: at(2))

    XCTAssertEqual(move.add, [at(7)])
  }

  func testAnUnansweredMediumAlarmIsMissedAfterItsLastRing() {
    XCTAssertTrue(RingSessionPolicy.expired(cascade("medium"), holds: [:], now: at(9)).isEmpty)
    XCTAssertEqual(
      RingSessionPolicy.expired(cascade("medium"), holds: [:], now: at(11)).count, 1)
  }

  func testAnAlarmStillAlertingIsLiveHoweverLongItRings() {
    let records = cascade("light")
    let alerting: Set<UUID> = [records[0].id]

    XCTAssertTrue(
      RingSessionPolicy.expired(records, holds: [:], alerting: alerting, now: at(20)).isEmpty)
    XCTAssertEqual(
      RingSessionPolicy.active(records, holds: [:], alerting: alerting, now: at(20))?["state"]
        as? String, "ringing")
  }

  func testAMediumOccurrenceArmedWithTwelveRingsLosesTheExtras() {
    let twelve = FajrCascadePolicy.cascadeOffsetsSeconds.map {
      FajrAlarmRecord(
        id: UUID(), fireAt: start.addingTimeInterval($0), cascadeStart: start,
        isDryRun: false, prayer: "asr", strictness: "medium")
    }

    let plan = AlarmSyncPlanner.plan(
      desired: [DesiredAlarm(prayer: "asr", scheduledAt: start, strictness: "medium")],
      registered: twelve, now: at(-60))

    XCTAssertEqual(plan.toAdd.count, 1)
    XCTAssertEqual(plan.replacedRecordIds.count, 9)
  }

  func testAStrictAlarmSilencedUnderAChallengeKeepsARingAhead() {
    let strict = cascade("strict", prayer: "fajr")
    let holds = ["asr|1": at(20)]

    XCTAssertEqual(RingSessionPolicy.backupRing(strict, holds: holds, now: at(14)), at(19))
    XCTAssertNil(RingSessionPolicy.backupRing(strict, holds: holds, now: at(2)))
    XCTAssertNil(RingSessionPolicy.backupRing(strict, holds: [:], now: at(14)))
  }

  func testAnOpenChallengeIsNotMissed() {
    let records = cascade("medium")
    let holds = [records[0].occurrence.storageKey: at(20)]

    XCTAssertTrue(RingSessionPolicy.expired(records, holds: holds, now: at(15)).isEmpty)
  }

  func testAStartedStrictFajrIsNeverExpiredHere() {
    XCTAssertTrue(
      RingSessionPolicy.expired(cascade("strict", prayer: "fajr"), holds: [:], now: at(2000))
        .isEmpty)
  }

  func testAMediumAlarmBetweenRingsIsSnoozedWithItsNextRing() {
    let active = RingSessionPolicy.active(cascade("medium"), holds: [:], now: at(2))

    XCTAssertEqual(active?["state"] as? String, "snoozed")
    XCTAssertEqual(
      active?["nextRingAtEpochMillis"] as? Int64, Int64(at(5).timeIntervalSince1970 * 1000))
  }

  private func snoozeAt(_ minutes: Double, _ records: [FajrAlarmRecord]) -> [String: RingSessionPolicy.Snooze]
  {
    [records[0].occurrence.storageKey: .init(at: at(minutes), until: at(minutes + 5))]
  }

  func testASnoozedStrictAlarmReportsTheNextCascadeRing() {
    for isDryRun in [false, true] {
      let records = cascade("strict", prayer: "fajr").map {
        FajrAlarmRecord(
          id: $0.id, fireAt: $0.fireAt, cascadeStart: $0.cascadeStart, isDryRun: isDryRun,
          prayer: $0.prayer, strictness: $0.strictness)
      }

      let active = RingSessionPolicy.active(
        records, holds: [:], snoozes: snoozeAt(2, records), now: at(3))

      XCTAssertEqual(active?["state"] as? String, "snoozed")
      XCTAssertEqual(
        active?["nextRingAtEpochMillis"] as? Int64, Int64(at(5).timeIntervalSince1970 * 1000))
    }
  }

  func testTheFirstRingAfterASnoozeEndsIt() {
    let records = cascade("strict", prayer: "fajr")

    let active = RingSessionPolicy.active(
      records, holds: [:], snoozes: snoozeAt(2, records), now: at(5.5))

    XCTAssertEqual(active?["state"] as? String, "ringing")
  }

  func testAnAlarmStillAlertingIsNotReportedSnoozed() {
    let records = cascade("strict", prayer: "fajr")

    let active = RingSessionPolicy.active(
      records, holds: [:], snoozes: snoozeAt(2, records), alerting: [records[0].id], now: at(3))

    XCTAssertEqual(active?["state"] as? String, "ringing")
  }

  func testAStrictAlarmStoppedWithoutSnoozingStaysRinging() {
    let active = RingSessionPolicy.active(
      cascade("strict", prayer: "fajr"), holds: [:], now: at(2))

    XCTAssertEqual(active?["state"] as? String, "ringing")
  }

  func testOnlyARingAfterTheSnoozeSoundsThroughIt() {
    let records = cascade("strict", prayer: "fajr")
    let snooze = RingSessionPolicy.Snooze(at: at(2), until: at(7))

    XCTAssertFalse(RingSessionPolicy.ringsThrough(snooze, records[0]))
    XCTAssertTrue(RingSessionPolicy.ringsThrough(snooze, records[1]))
  }

  func testASnoozedAlarmCannotBeSnoozedAgain() {
    let first = cascade("strict", prayer: "fajr")[0]

    XCTAssertFalse(PendingTrigger(record: first, now: at(2)).snoozeUsed)
    XCTAssertTrue(PendingTrigger(record: first, now: at(2), snoozed: true).snoozeUsed)
  }
}
