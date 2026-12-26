import XCTest

@testable import Runner

private let start = Date(timeIntervalSince1970: 1_800_000_000)

private func at(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }

private func millis(_ minutes: Double) -> Int64 { Int64(at(minutes).timeIntervalSince1970 * 1000) }

private func cascade(
  _ prayer: String, _ minutes: Double, _ strictness: String = "strict", isDryRun: Bool = false
) -> [FajrAlarmRecord] {
  FajrCascadePolicy.cascade(
    start: at(minutes), prayer: prayer, strictness: strictness, isDryRun: isDryRun)
}

private func member(
  _ prayer: String, _ minutes: Double, _ strictness: String = "strict"
) -> MergedMember {
  MergedMember(prayer: prayer, scheduledAtEpochMillis: millis(minutes), strictness: strictness)
}

private func key(_ prayer: String, _ minutes: Double) -> AlarmOccurrenceKey {
  AlarmOccurrenceKey(prayer: prayer, epochMillis: millis(minutes))
}

private func prayers(_ maps: [[String: Any]]) -> [String] {
  maps.compactMap { $0["prayer"] as? String }
}

private func mergedPrayers(_ map: [String: Any]?) -> [String] {
  prayers(map?["merged"] as? [[String: Any]] ?? [])
}

final class DueAlarmsTests: XCTestCase {
  func testDueOccurrencesAreListedOldestFirst() {
    let records = cascade("asr", 10) + cascade("dhuhr", 0)

    let due = RingSessionPolicy.due(records, holds: [:], now: at(12))

    XCTAssertEqual(prayers(due), ["dhuhr", "asr"])
  }

  func testAMergedMemberIsListedUnderItsLeadOnly() {
    let merges = MergeGroups().merging(member("dhuhr", 0), into: key("asr", 10))
    let records = cascade("asr", 10) + cascade("dhuhr", 0)

    let due = RingSessionPolicy.due(records, holds: [:], merges: merges, now: at(12))

    XCTAssertEqual(prayers(due), ["asr"])
    XCTAssertEqual(mergedPrayers(due.first), ["dhuhr"])
  }

  func testAMemberIsNeverTheActiveAlarm() {
    let merges = MergeGroups().merging(member("asr", 10), into: key("dhuhr", 0))
    let records = cascade("asr", 10) + cascade("dhuhr", 0)

    let active = RingSessionPolicy.active(records, holds: [:], merges: merges, now: at(12))

    XCTAssertEqual(active?["prayer"] as? String, "dhuhr")
  }

  func testAskingForAMembersPrayerReportsItWithTheLeadsState() {
    let merges = MergeGroups().merging(member("dhuhr", 0, "light"), into: key("asr", 10))
    let holds = [key("asr", 10).storageKey: at(20)]

    let active = RingSessionPolicy.active(
      cascade("asr", 10, "medium"), prayer: "dhuhr", holds: holds, merges: merges, now: at(12))

    XCTAssertEqual(active?["prayer"] as? String, "dhuhr")
    XCTAssertEqual(active?["scheduledAtEpochMillis"] as? Int64, millis(0))
    XCTAssertEqual(active?["strictness"] as? String, "light")
    XCTAssertEqual(active?["state"] as? String, "challenge")
    XCTAssertEqual(mergedPrayers(active), [])
  }

  func testAStrictAlarmWhoseCascadeRanOutIsStillDue() {
    let records = cascade("fajr", 0)

    XCTAssertNil(RingSessionPolicy.active(records, holds: [:], now: at(60)))
    XCTAssertEqual(prayers(RingSessionPolicy.due(records, holds: [:], now: at(60))), ["fajr"])
  }

  func testAWaitingStrictAlarmStopsBeingDueAfterTwoHours() {
    XCTAssertTrue(
      RingSessionPolicy.due(cascade("fajr", 0), holds: [:], now: at(121)).isEmpty)
  }

  func testATestArmWhoseCascadeRanOutIsNotKeptWaiting() {
    XCTAssertTrue(
      RingSessionPolicy.due(cascade("fajr", 0, isDryRun: true), holds: [:], now: at(60)).isEmpty)
  }

  func testASnoozedStrictAlarmReportsItsSnoozeAsSpent() {
    let records = cascade("fajr", 0)
    let snoozes = [key("fajr", 0).storageKey: RingSessionPolicy.Snooze(at: at(2), until: at(7))]

    let fresh = RingSessionPolicy.active(records, holds: [:], now: at(3))
    let snoozed = RingSessionPolicy.active(records, holds: [:], snoozes: snoozes, now: at(3))

    XCTAssertEqual(fresh?["snoozeUsed"] as? Bool, false)
    XCTAssertEqual(snoozed?["snoozeUsed"] as? Bool, true)
  }
}

final class AbsorbDecisionTests: XCTestCase {
  private func decide(
    _ member: MergedMember, into lead: AlarmOccurrenceKey, _ records: [FajrAlarmRecord],
    merges: MergeGroups = MergeGroups(), now: Date = at(12)
  ) -> MergePolicy.Absorb {
    let due = RingSessionPolicy.dueKeys(records, holds: [:], merges: merges, now: now)
    return MergePolicy.absorb(
      member, into: lead, records: records, merges: merges, due: due, now: now)
  }

  func testADueMemberJoinsADueLead() {
    let records = cascade("dhuhr", 0) + cascade("asr", 10)

    XCTAssertEqual(decide(member("dhuhr", 0), into: key("asr", 10), records), .cancelMember)
  }

  func testAMemberKeepsRingingWhenTheLeadIsNotDue() {
    let records = cascade("dhuhr", 0, "light") + cascade("asr", 10)

    XCTAssertEqual(decide(member("asr", 10), into: key("dhuhr", 0), records), .ignore)
  }

  func testAnOccurrenceThatHasNotStartedIsNeverAbsorbed() {
    let records = cascade("dhuhr", 0) + cascade("asr", 30)

    XCTAssertEqual(decide(member("asr", 30), into: key("dhuhr", 0), records), .ignore)
  }

  func testATestArmIsNeverAbsorbed() {
    let records = cascade("fajr", 0, isDryRun: true) + cascade("asr", 10)

    XCTAssertEqual(decide(member("fajr", 0), into: key("asr", 10), records), .ignore)
  }

  func testATestArmNeverLeadsARealAlarm() {
    let records = cascade("asr", 0) + cascade("fajr", 10, isDryRun: true)

    XCTAssertEqual(decide(member("asr", 0), into: key("fajr", 10), records), .ignore)
  }

  func testAnOccurrenceThatAlreadyEndedGetsNoEntry() {
    XCTAssertEqual(decide(member("dhuhr", 0), into: key("asr", 10), cascade("asr", 10)), .ignore)
  }

  func testAbsorbingTheSameMemberAgainIsAccepted() {
    let merges = MergeGroups().merging(member("dhuhr", 0), into: key("asr", 10))

    XCTAssertEqual(
      decide(member("dhuhr", 0), into: key("asr", 10), cascade("asr", 10), merges: merges),
      .cancelMember)
  }

  func testAbsorbingALeadIntoItsOwnMemberHandsItsRingsOver() {
    let merges = MergeGroups().merging(member("dhuhr", 0), into: key("asr", 10))

    XCTAssertEqual(
      decide(member("asr", 10), into: key("dhuhr", 0), cascade("asr", 10), merges: merges),
      .handOver)
  }
}

final class MergeGroupsTests: XCTestCase {
  private let asr = key("asr", 10)

  func testAbsorbingTwiceKeepsOneEntry() {
    let merges = MergeGroups()
      .merging(member("dhuhr", 0), into: asr)
      .merging(member("dhuhr", 0), into: asr)

    XCTAssertEqual(merges.members(of: asr), [member("dhuhr", 0)])
  }

  func testAnAbsorbedLeadsMembersMoveToTheNewLead() {
    let merges = MergeGroups()
      .merging(member("dhuhr", 0), into: asr)
      .merging(member("asr", 10), into: key("maghrib", 20))

    XCTAssertEqual(
      merges.members(of: key("maghrib", 20)), [member("dhuhr", 0), member("asr", 10)])
    XCTAssertTrue(merges.members(of: asr).isEmpty)
  }

  func testSwappingRolesLeavesNoCycle() {
    let merges = MergeGroups()
      .merging(member("dhuhr", 0), into: asr)
      .merging(member("asr", 10), into: key("dhuhr", 0))

    XCTAssertEqual(merges.members(of: key("dhuhr", 0)), [member("asr", 10)])
    XCTAssertNil(merges.lead(of: key("dhuhr", 0)))
    XCTAssertEqual(merges.lead(of: asr), key("dhuhr", 0))
  }

  func testEndingTheLeadDropsItsMembers() {
    let merges = MergeGroups()
      .merging(member("dhuhr", 0), into: asr)
      .ending([asr])

    XCTAssertEqual(merges, MergeGroups())
  }

  func testEndingAMemberKeepsTheOthers() {
    let merges = MergeGroups()
      .merging(member("dhuhr", 0), into: asr)
      .merging(member("isha", 5), into: asr)
      .ending([key("dhuhr", 0)])

    XCTAssertEqual(merges.members(of: asr), [member("isha", 5)])
  }

  func testEndingAPrayerWithoutATimeAlsoEndsItAsAMember() {
    let merges = MergeGroups()
      .merging(member("dhuhr", 0), into: asr)
      .ending([], everyMemberOf: "dhuhr")

    XCTAssertEqual(merges, MergeGroups())
  }

  func testAMissedLeadFinishesALightMemberAsStopped() {
    let merges = MergeGroups()
      .merging(member("dhuhr", 0, "light"), into: asr)
      .merging(member("isha", 5, "medium"), into: asr)

    let finished = merges.finishing(asr, outcome: FinishedAlarmRecord.missed)

    XCTAssertEqual(finished.members.map(\.outcome), ["stopped", "missed"])
    XCTAssertEqual(finished.merges, MergeGroups())
  }

  func testAStoppedLeadStopsItsMembers() {
    let merges = MergeGroups().merging(member("dhuhr", 0, "light"), into: asr)

    let finished = merges.finishing(asr, outcome: FinishedAlarmRecord.stopped)

    XCTAssertEqual(finished.members.map(\.outcome), ["stopped"])
  }

  func testAMemberLeftForTwelveHoursIsMissed() {
    let merges = MergeGroups().merging(member("dhuhr", 0), into: asr)

    XCTAssertTrue(merges.expiring(now: at(12 * 60 - 1)).members.isEmpty)
    XCTAssertEqual(merges.expiring(now: at(12 * 60)).members.map(\.outcome), ["missed"])
    XCTAssertEqual(merges.expiring(now: at(12 * 60)).merges, MergeGroups())
  }

  func testAStaleFajrMemberIsDroppedWithoutAnOutcome() {
    let merges = MergeGroups().merging(member("fajr", 0), into: asr)

    let expired = merges.expiring(now: at(13 * 60))

    XCTAssertTrue(expired.members.isEmpty)
    XCTAssertEqual(expired.merges, MergeGroups())
  }

  func testEntriesSurviveStorage() {
    let merges = MergeGroups()
      .merging(member("dhuhr", 0, "light"), into: asr)

    XCTAssertEqual(MergeGroups(stored: merges.stored), merges)
  }
}

final class HandOverTests: XCTestCase {
  func testTheNewLeadTakesTheOldLeadsRingTimes() {
    let old = cascade("asr", 10, "medium")

    let moved = MergePolicy.handOver(old, to: member("dhuhr", 0, "medium"), now: at(12))

    XCTAssertEqual(moved.map(\.fireAt), old.map(\.fireAt))
    XCTAssertEqual(Set(moved.map(\.occurrence)), [key("dhuhr", 0)])
    XCTAssertTrue(Set(moved.map(\.id)).isDisjoint(with: old.map(\.id)))
  }

  func testAHandOverDuringTheLastRingKeepsOneAhead() {
    let old = cascade("asr", 10, "light")

    let moved = MergePolicy.handOver(
      old, to: member("dhuhr", 0, "light"), alerting: [old[0].id], now: at(11))

    XCTAssertEqual(moved.map(\.fireAt), [at(10), at(16)])
  }

  func testAHandOverAfterTheLastRingAddsNone() {
    let moved = MergePolicy.handOver(
      cascade("asr", 10, "light"), to: member("dhuhr", 0, "light"), now: at(30))

    XCTAssertEqual(moved.map(\.fireAt), [at(10)])
  }
}

/// Fajr rings until T+15; a second strict alarm rings from T+12 to T+27.
final class HandedRingsTests: XCTestCase {
  private let fajr = cascade("fajr", 0)
  private let second = cascade("isha", 12)

  private func handed(
    _ member: [FajrAlarmRecord], to lead: [FajrAlarmRecord], now: Date
  ) -> [Date] {
    MergePolicy.handedToLead(member, lead: lead, now: now).map(\.fireAt)
  }

  func testTheMembersLaterRingsMoveUnderTheLead() {
    let added = MergePolicy.handedToLead(second, lead: fajr, now: at(13))

    XCTAssertEqual(added.map(\.fireAt), second.map(\.fireAt).filter { $0 > at(15) })
    XCTAssertEqual(added.last?.fireAt, at(27))
    XCTAssertEqual(Set(added.map(\.occurrence)), [key("fajr", 0)])
    XCTAssertEqual(Set(added.map(\.strictness)), ["strict"])
  }

  func testAMemberThatEndsEarlierThanTheLeadAddsNothing() {
    XCTAssertEqual(handed(fajr, to: second, now: at(13)), [])
  }

  func testALeadThatRangOutTakesEveryRingStillAhead() {
    XCTAssertEqual(
      handed(second, to: fajr, now: at(20)), second.map(\.fireAt).filter { $0 > at(20) })
  }

  func testALightLeadTakesNothing() {
    XCTAssertEqual(handed(second, to: cascade("asr", 0, "light"), now: at(13)), [])
  }

  func testAMediumLeadKeepsThreeRingsEndingNoEarlierThanTheMember() {
    let lead = cascade("asr", 0, "medium")

    XCTAssertEqual(handed(cascade("isha", 2), to: lead, now: at(3)), [at(17)])
  }

  func testAMediumMergeCountsItsThreeRingsFromTheMerge() {
    let lead = cascade("asr", 0, "medium")
    let added = MergePolicy.handedToLead(
      cascade("maghrib", 8, "medium"), lead: lead, now: at(9))
    let merged = MergePolicy.restartingCount(lead, now: at(9)) + added

    let held = RingSessionPolicy.postpone(merged, now: at(9))

    XCTAssertEqual(held.add, [at(14), at(19), at(24)])
  }

  func testAStrictMergeKeepsTheUsedRings() {
    XCTAssertEqual(MergePolicy.restartingCount(fajr, now: at(13)), fajr)
  }

  func testTheLeadStaysActiveWhileATakenOverRingIsAhead() {
    let records = fajr + MergePolicy.handedToLead(second, lead: fajr, now: at(13))

    let active = RingSessionPolicy.active(records, holds: [:], now: at(22))

    XCTAssertEqual(active?["state"] as? String, "ringing")
  }

  func testEndingTheLeadCancelsTheRingsItTookOver() {
    let added = MergePolicy.handedToLead(second, lead: fajr, now: at(13))

    let ended = FajrCascadePolicy.recordsToEnd(
      fajr + added, prayer: "fajr", cascadeStartMillis: millis(0), isDryRun: false, now: at(14))

    XCTAssertEqual(ended, fajr + added)
  }
}

@MainActor
final class MergeExecutorTests: XCTestCase {
  private let lead = key("fajr", -13)
  private let member = key("isha", -1)

  private func ringing() -> FakeRegistry {
    let fake = FakeRegistry()
    fake.records = cascade("fajr", -13) + cascade("isha", -1)
    fake.alarms = Set(fake.records.map(\.id))
    return fake
  }

  private func absorb(
    _ fake: FakeRegistry, stillWanted: () -> Bool = { true }, commit: () -> Void
  ) async -> Bool {
    await MergeExecutor.absorb(
      member, into: lead, isNewMember: true, fake.registry, stillWanted: stillWanted,
      commit: commit)
  }

  func testTheMemberIsCancelledOnlyAfterTheLeadHoldsItsRings() async {
    let fake = ringing()
    var leadEndsAt: Date?

    let absorbed = await absorb(fake) {
      leadEndsAt = FajrCascadePolicy.records(fake.records, in: lead).map(\.fireAt).max()
    }

    XCTAssertTrue(absorbed)
    XCTAssertEqual(leadEndsAt, at(14))
    XCTAssertEqual(Set(fake.records.map(\.id)), fake.alarms)
  }

  func testARefusalPartWayKeepsTheMemberRingingByItself() async {
    let fake = ringing()
    let before = fake.records
    fake.capacity = fake.alarms.count + 3
    var committed = false

    let absorbed = await absorb(fake) { committed = true }

    XCTAssertFalse(absorbed)
    XCTAssertFalse(committed)
    XCTAssertEqual(fake.records, before)
    XCTAssertEqual(fake.alarms, Set(before.map(\.id)))
  }

  func testAnAlarmEndedMeanwhileAbandonsTheMerge() async {
    let fake = ringing()
    let before = fake.records
    var ended = false
    fake.onSchedule = { ended = true }
    var committed = false

    let absorbed = await absorb(fake, stillWanted: { !ended }) { committed = true }

    XCTAssertFalse(absorbed)
    XCTAssertFalse(committed)
    XCTAssertEqual(fake.records, before)
  }
}
