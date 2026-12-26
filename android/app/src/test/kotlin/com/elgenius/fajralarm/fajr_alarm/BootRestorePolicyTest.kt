package com.elgenius.fajralarm.fajr_alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class BootRestorePolicyTest {
    private val now = 10_000_000L
    private val minute = 60_000L

    private fun alarm(prayer: String, at: Long, dry: Boolean = false) = Occurrence(prayer, at, "strict", dry)

    @Test
    fun futureOccurrenceIsReRegisteredAtItsOwnTime() {
        val future = alarm("fajr", now + 5 * minute)
        val decision = BootRestorePolicy.decide(listOf(future), now)

        assertEquals(listOf(Registration(future, future.scheduledAtEpochMillis)), decision.register)
        assertTrue(decision.drop.isEmpty())
    }

    @Test
    fun recentlyOverdueOccurrenceRingsInAboutOneSecond() {
        val overdue = alarm("fajr", now - 5 * minute)
        val decision = BootRestorePolicy.decide(listOf(overdue), now)

        assertEquals(listOf(Registration(overdue, now + 1_000L)), decision.register)
    }

    @Test
    fun occurrenceOverdueByExactlyTheGraceIsDropped() {
        val stale = alarm("fajr", now - BootRestorePolicy.STALE_GRACE_MS)
        val decision = BootRestorePolicy.decide(listOf(stale), now)

        assertTrue(decision.register.isEmpty())
        assertEquals(listOf(stale), decision.drop)
    }

    @Test
    fun restoreDropsAllButTheNewestOverdueAlarm() {
        val older = alarm("fajr", now - 20 * minute)
        val newest = alarm("dhuhr", now - 2 * minute)
        val decision = BootRestorePolicy.decide(listOf(older, newest), now)

        assertEquals(listOf(newest), decision.register.map { it.occurrence })
        assertEquals(listOf(older), decision.drop)
    }

    @Test
    fun overdueDryRunIsAlwaysDropped() {
        val dryRun = alarm("fajr", now - minute, dry = true)
        val decision = BootRestorePolicy.decide(listOf(dryRun), now)

        assertTrue(decision.register.isEmpty())
        assertEquals(listOf(dryRun), decision.drop)
    }

    @Test
    fun futureAlarmsStillRegisterAlongsideTheSingleOverdueRing() {
        val overdue = alarm("fajr", now - minute)
        val future = alarm("dhuhr", now + 60 * minute)
        val decision = BootRestorePolicy.decide(listOf(future, overdue), now)

        assertEquals(listOf(overdue, future), decision.register.map { it.occurrence })
    }

    @Test
    fun overdueDryRunDoesNotBlockARealOverdueAlarm() {
        val real = alarm("fajr", now - 10 * minute)
        val dryRun = alarm("fajr", now - minute, dry = true)
        val decision = BootRestorePolicy.decide(listOf(real, dryRun), now)

        assertEquals(listOf(real), decision.register.map { it.occurrence })
        assertEquals(listOf(dryRun), decision.drop)
    }

    @Test
    fun alarmThatWasRingingAtRebootRingsAgain() {
        val ringing = alarm("fajr", now - 5 * minute)

        val resumable = BootRestorePolicy.resumable(listOf(ringing), emptyList(), now)
        val decision = BootRestorePolicy.decide(emptyList(), now, resumable)

        assertEquals(listOf(Registration(ringing, now + 1_000L)), decision.register)
        assertTrue(decision.drop.isEmpty())
    }

    @Test
    fun snoozedAlarmIsLeftToItsSnooze() {
        val ringing = alarm("fajr", now - 5 * minute)
        val snooze = SnoozeRecord("fajr", ringing.scheduledAtEpochMillis, "strict", false, now + minute, now)

        assertTrue(BootRestorePolicy.resumable(listOf(ringing), listOf(snooze), now).isEmpty())
    }

    @Test
    fun ringingAlarmOlderThanTheGraceStaysQuiet() {
        val old = alarm("fajr", now - BootRestorePolicy.STALE_GRACE_MS)

        assertTrue(BootRestorePolicy.decide(emptyList(), now, listOf(old)).register.isEmpty())
    }

    @Test
    fun onlyTheNewestOfRingingAndOverdueRings() {
        val ringing = alarm("asr", now - 10 * minute)
        val overdue = alarm("maghrib", now - minute)

        val decision = BootRestorePolicy.decide(listOf(overdue), now, listOf(ringing))

        assertEquals(listOf(overdue), decision.register.map { it.occurrence })
    }

    @Test
    fun aStrictAlarmAlreadySoundingIsNotResumedAgain() {
        val ringing = alarm("fajr", now - minute)

        assertTrue(BootRestorePolicy.resumable(listOf(ringing), emptyList(), now, ringing.key).isEmpty())
    }

    @Test
    fun aLeadOlderThanTheGraceRingsAgainWhenItsMemberIsRecent() {
        val lead = alarm("asr", now - 2 * BootRestorePolicy.STALE_GRACE_MS)
        val entries = listOf(MergeEntry(lead.key, Occurrence("maghrib", now - minute, "light")))

        val decision = BootRestorePolicy.decide(emptyList(), now, listOf(lead)) { MergePolicy.latestAt(entries, it) }

        assertEquals(listOf(lead), decision.register.map { it.occurrence })
    }

    @Test
    fun aMemberDoesNotRingByItselfAfterAReboot() {
        val lead = alarm("asr", now - 5 * minute)
        val member = alarm("dhuhr", now - 6 * minute)

        val resumable = BootRestorePolicy.resumable(listOf(member, lead), emptyList(), now, members = setOf(member.key))

        assertEquals(listOf(lead), resumable)
    }
}
