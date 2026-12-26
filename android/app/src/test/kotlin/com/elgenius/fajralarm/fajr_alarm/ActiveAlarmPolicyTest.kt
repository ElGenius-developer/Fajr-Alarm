package com.elgenius.fajralarm.fajr_alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ActiveAlarmPolicyTest {
    private val start = 100_000_000L
    private val medium = Occurrence("asr", start, "medium")

    @Test
    fun aSilentSessionIsSnoozedWithItsNextRing() {
        val session = RingSessionPolicy.stop(RingSessionPolicy.ring(null, medium, start)).session!!

        val active = ActiveAlarmPolicy.active(null, listOf(session), emptyList(), start + 1_000)

        assertEquals("snoozed", active?.get("state"))
        assertEquals(start + 300_000, active?.get("nextRingAtEpochMillis"))
    }

    @Test
    fun aSnoozedStrictAlarmIsActive() {
        val snooze = SnoozeRecord("fajr", start, "strict", false, start + 300_000, start)

        val active = ActiveAlarmPolicy.active(null, emptyList(), listOf(snooze), start + 1_000)

        assertEquals("fajr", active?.get("prayer"))
        assertEquals("snoozed", active?.get("state"))
        assertEquals(start + 300_000, active?.get("nextRingAtEpochMillis"))
    }

    @Test
    fun nothingIsActiveWithoutRingingSessionOrSnooze() {
        assertNull(ActiveAlarmPolicy.active(null, emptyList(), emptyList(), start))
    }

    @Test
    fun onlyNonFajrStrictAlarmsGoUnansweredHere() {
        val old = start - ActiveAlarmPolicy.UNANSWERED_AFTER_MS
        val started = listOf(Occurrence("fajr", old, "strict"), Occurrence("isha", old, "strict"), Occurrence("asr", old, "medium"))

        assertEquals(listOf("isha"), ActiveAlarmPolicy.unanswered(started, start).map { it.prayer })
    }

    @Test
    fun asksForOnePrayerEvenWhenAnotherIsMoreRecent() {
        val fajr = SnoozeRecord("fajr", start, "strict", false, start + 300_000, start)
        val asr = RingSessionPolicy.ring(null, medium.copy(scheduledAtEpochMillis = start + 1), start)

        val active = ActiveAlarmPolicy.active(null, listOf(asr), listOf(fajr), start + 1_000, prayer = "fajr")

        assertEquals("fajr", active?.get("prayer"))
    }

    @Test
    fun aMemberIsReportedAsItselfWithItsLeadsState() {
        val lead = SnoozeRecord("maghrib", start + 1, "strict", false, start + 300_000, start)
        val entries = listOf(MergeEntry(lead.occurrenceKey, medium))

        val active = ActiveAlarmPolicy.active(null, emptyList(), listOf(lead), start + 1_000, "asr", entries)

        assertEquals("asr", active?.get("prayer"))
        assertEquals(start, active?.get("scheduledAtEpochMillis"))
        assertEquals("snoozed", active?.get("state"))
        assertEquals(true, active?.get("snoozeUsed"))
    }

    @Test
    fun everyDueAlarmIsListedOldestFirstWithItsMembers() {
        val strict = Occurrence("maghrib", start + 2_000, "strict")
        val session = RingSessionPolicy.ring(null, medium, start)
        val light = Occurrence("dhuhr", start - 1_000, "light")
        val entries = listOf(MergeEntry(strict.key, light))

        val all = ActiveAlarmPolicy.all(strict, listOf(session), emptyList(), emptyList(), entries, start + 3_000)

        assertEquals(listOf("asr", "maghrib"), all.map { it["prayer"] })
        assertEquals(
            listOf(mapOf("prayer" to "dhuhr", "scheduledAtEpochMillis" to start - 1_000, "strictness" to "light")),
            all.last()["merged"],
        )
    }
}
