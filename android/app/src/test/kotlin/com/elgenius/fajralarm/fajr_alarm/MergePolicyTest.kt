package com.elgenius.fajralarm.fajr_alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class MergePolicyTest {
    private val start = 100_000_000L
    private val minute = 60_000L
    private val hour = 60 * minute

    private val dhuhr = Occurrence("dhuhr", start, "light")
    private val asr = Occurrence("asr", start + 10 * minute, "medium")
    private val maghrib = Occurrence("maghrib", start + 20 * minute, "strict")

    private fun held(occurrence: Occurrence, atEpochMillis: Long) =
        RingSessionPolicy.hold(RingSessionPolicy.ring(null, occurrence, start), atEpochMillis).session!!

    @Test
    fun theStricterAlarmLeadsEvenWhenItIsOlder() {
        val older = Occurrence("dhuhr", start, "medium")
        val newer = Occurrence("asr", start + minute, "light")

        assertEquals(older, MergePolicy.lead(listOf(older, newer)))
    }

    @Test
    fun betweenEquallyStrictAlarmsTheLaterLeads() {
        val older = Occurrence("dhuhr", start, "medium")

        assertEquals(asr, MergePolicy.lead(listOf(asr, older)))
    }

    @Test
    fun fajrLeadsOverALaterStrictAlarm() {
        val fajr = Occurrence("fajr", start, "strict")

        assertEquals(fajr, MergePolicy.lead(listOf(fajr, maghrib)))
    }

    @Test
    fun aChainOfThreeAlarmsEndsUpUnderTheLastLead() {
        val first = MergePolicy.absorb(emptyList(), dhuhr, asr.key)

        val entries = MergePolicy.absorb(first, asr, maghrib.key)

        assertEquals(listOf(dhuhr, asr), MergePolicy.membersOf(entries, maghrib.key))
        assertTrue(MergePolicy.membersOf(entries, asr.key).isEmpty())
    }

    @Test
    fun mergingALeadIntoItsOwnMemberSwapsTheirRoles() {
        val grouped = MergePolicy.absorb(emptyList(), dhuhr, asr.key)

        val swapped = MergePolicy.absorb(grouped, asr, dhuhr.key)

        assertEquals(listOf(MergeEntry(dhuhr.key, asr)), swapped)
    }

    @Test
    fun aNewLeadFromASwapAlwaysHasARingAhead() {
        var spent = RingSessionPolicy.ring(null, asr, start)
        repeat(2) { spent = RingSessionPolicy.ring(spent, asr, start) }

        val session = MergePolicy.handOver(spent, dhuhr, start + hour)

        assertEquals(dhuhr, session.occurrence)
        assertEquals(true, session.followUpRings)
        assertEquals(start + hour + 5 * minute, session.followUpAtEpochMillis)
    }

    @Test
    fun aNewLightAlarmBringsASnoozedStrictOneForward() {
        val snooze = SnoozeRecord("maghrib", maghrib.scheduledAtEpochMillis, "strict", false, start + hour, start)
        val light = Occurrence("isha", start + 30 * minute, "light")
        val due = MergePolicy.due(null, emptyList(), listOf(snooze), emptyList(), emptyList(), start + 30 * minute)

        val decision = MergePolicy.onFired(light, due, null, emptyList())

        assertEquals(MergeDecision.Ring(maghrib, listOf(light)), decision)
    }

    @Test
    fun aSilentStrictAlarmIsDueForTwoHoursOnly() {
        val started = listOf(maghrib)

        val before = MergePolicy.due(null, emptyList(), emptyList(), started, emptyList(), maghrib.scheduledAtEpochMillis + hour)
        val after = MergePolicy.due(null, emptyList(), emptyList(), started, emptyList(), maghrib.scheduledAtEpochMillis + 2 * hour)

        assertEquals(listOf(maghrib), before)
        assertTrue(after.isEmpty())
    }

    @Test
    fun aTestArmRingingIsNeverDueForMerging() {
        val testArm = Occurrence("fajr", start, "strict", isDryRun = true)

        val due = MergePolicy.due(testArm, emptyList(), emptyList(), emptyList(), emptyList(), start)

        assertTrue(due.isEmpty())
    }

    @Test
    fun aMediumAlarmJoinsAnOpenMediumChallengeSilently() {
        val older = Occurrence("dhuhr", start, "medium")

        val decision = MergePolicy.onFired(asr, listOf(older), older, emptyList())

        assertEquals(MergeDecision.Silent(older), decision)
    }

    @Test
    fun aStrictAlarmDoesNotJoinAnOpenMediumChallenge() {
        val open = held(asr, start + 20 * minute)

        val decision = MergePolicy.onFired(maghrib, listOf(asr), asr, emptyList())

        assertEquals(MergeDecision.Alone, decision)
        assertEquals(open, MergePolicy.blockingChallenge(maghrib, listOf(open), start + 20 * minute))
    }

    @Test
    fun theWaitingStrictAlarmIsReleasedWhenTheHoldIsNotRenewed() {
        val open = held(asr, start + 20 * minute)
        val later = start + 20 * minute + MergePolicy.HOLD_FRESH_MS

        assertNotNull(MergePolicy.blockingChallenge(maghrib, listOf(open), later - 1))
        assertNull(MergePolicy.blockingChallenge(maghrib, listOf(open), later))
    }

    @Test
    fun aMemberDeliveredAgainRingsItsLeadInsteadOfItself() {
        val entries = listOf(MergeEntry(maghrib.key, asr))

        val decision = MergePolicy.onFired(asr, listOf(maghrib), null, entries)

        assertEquals(MergeDecision.Ring(maghrib, listOf(asr)), decision)
    }

    @Test
    fun aMemberDeliveredDuringItsLeadsChallengeStaysSilent() {
        val lead = Occurrence("maghrib", start + 20 * minute, "medium")
        val entries = listOf(MergeEntry(lead.key, dhuhr))

        val decision = MergePolicy.onFired(dhuhr, listOf(lead), lead, entries)

        assertEquals(MergeDecision.Silent(lead), decision)
    }

    @Test
    fun aMergedLeadOutlivesAStopThatMayHaveBeenForAMember() {
        val entries = listOf(MergeEntry(maghrib.key, asr))

        assertTrue(MergePolicy.outlivesStop(maghrib, entries, emptyList(), start + hour))
    }

    @Test
    fun aSnoozedMergedLeadStops() {
        val entries = listOf(MergeEntry(maghrib.key, asr))
        val snooze = SnoozeRecord("maghrib", maghrib.scheduledAtEpochMillis, "strict", false, start + hour, start)

        assertFalse(MergePolicy.outlivesStop(maghrib, entries, listOf(snooze), start + 30 * minute))
    }

    @Test
    fun endingTheLeadDropsItsMembers() {
        val entries = listOf(MergeEntry(maghrib.key, asr), MergeEntry(maghrib.key, dhuhr))

        assertTrue(MergePolicy.end(entries, "maghrib").isEmpty())
    }

    @Test
    fun endingAMemberKeepsTheRestOfTheGroup() {
        val entries = listOf(MergeEntry(maghrib.key, asr), MergeEntry(maghrib.key, dhuhr))

        assertEquals(listOf(MergeEntry(maghrib.key, dhuhr)), MergePolicy.end(entries, "asr"))
    }

    @Test
    fun aMissedLeadFinishesItsLightMemberAsStopped() {
        val entries = listOf(MergeEntry(maghrib.key, dhuhr), MergeEntry(maghrib.key, asr))

        val finished = MergePolicy.finish(entries, maghrib.key, "missed", start + hour)

        assertEquals(listOf("dhuhr" to "stopped", "asr" to "missed"), finished.records.map { it.prayer to it.outcome })
        assertTrue(finished.entries.isEmpty())
    }

    @Test
    fun aMemberLeftForTwelveHoursIsFinishedExceptFajrWhichOnlyLeaves() {
        val fajr = Occurrence("fajr", start, "strict")
        val lead = OccurrenceKey("fajr", start + 24 * hour, false)
        val entries = listOf(MergeEntry(lead, fajr), MergeEntry(lead, asr))

        val expired = MergePolicy.expire(entries, asr.scheduledAtEpochMillis + 12 * hour)

        assertEquals(listOf("asr" to "missed"), expired.records.map { it.prayer to it.outcome })
        assertTrue(expired.entries.isEmpty())
    }

    @Test
    fun theGroupNamesItsPrayersOldestFirst() {
        val entries = listOf(MergeEntry(maghrib.key, asr), MergeEntry(maghrib.key, dhuhr))

        assertEquals(listOf("dhuhr", "asr", "maghrib"), MergePolicy.groupPrayers(entries, maghrib))
    }

    @Test
    fun theAppsMuteMovesToTheLeadThatAbsorbedTheRingingAlarm() {
        val entries = listOf(MergeEntry(maghrib.key, asr))

        assertTrue(MergePolicy.keepsAppMute(asr.key, maghrib.key, entries, appInFront = true))
    }

    @Test
    fun theAppsMuteDoesNotMoveToAnUnrelatedAlarm() {
        val entries = listOf(MergeEntry(maghrib.key, dhuhr))

        assertFalse(MergePolicy.keepsAppMute(asr.key, maghrib.key, entries, appInFront = true))
    }

    @Test
    fun theAppsMuteIsDroppedOnceTheAppIsNotInFront() {
        val entries = listOf(MergeEntry(maghrib.key, asr))

        assertFalse(MergePolicy.keepsAppMute(asr.key, maghrib.key, entries, appInFront = false))
    }

    @Test
    fun aSwappedLeadGoesOnExactlyWhereTheOldOneWas() {
        val previous = held(asr, start + 20 * minute)
        val promoted = Occurrence("dhuhr", start, "medium")

        val session = MergePolicy.handOver(previous, promoted, start + 21 * minute)

        assertEquals(previous.copy(prayer = "dhuhr", scheduledAtEpochMillis = start), session)
    }
}
