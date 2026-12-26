package com.elgenius.fajralarm.fajr_alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ServiceRecoveryPolicyTest {
    private val now = 100_000_000L
    private val minute = 60_000L

    private fun alarm(prayer: String, at: Long, dry: Boolean = false) = Occurrence(prayer, at, "strict", dry)

    @Test
    fun restartRingsTheLatestStartedAlarmAndQueuesTheOthers() {
        val older = alarm("asr", now - 30 * minute)
        val latest = alarm("maghrib", now - 2 * minute)

        val recovery = ServiceRecoveryPolicy.recover(listOf(latest, older), now)

        assertEquals(latest, recovery.ringing)
        assertEquals(listOf(older), recovery.waiting)
    }

    @Test
    fun restartOfADryRunStaysADryRun() {
        val dryRun = alarm("fajr", now - minute, dry = true)

        assertTrue(ServiceRecoveryPolicy.recover(listOf(dryRun), now).ringing.isDryRun)
    }

    @Test
    fun restartWithNoStartedRecordRingsARealFajr() {
        val recovery = ServiceRecoveryPolicy.recover(emptyList(), now)

        assertEquals(alarm("fajr", now), recovery.ringing)
    }

    @Test
    fun alarmsFromHoursAgoAreNotQueuedAgain() {
        val morning = alarm("fajr", now - 8 * 60 * minute)
        val latest = alarm("dhuhr", now - minute)

        assertTrue(ServiceRecoveryPolicy.recover(listOf(morning, latest), now).waiting.isEmpty())
    }

    @Test
    fun aMemberIsNotRecoveredInPlaceOfItsLead() {
        val lead = Occurrence("fajr", 1_000L, "strict")
        val member = Occurrence("dhuhr", 2_000L, "strict")

        val recovery = ServiceRecoveryPolicy.recover(listOf(lead, member), 3_000L, setOf(member.key))

        assertEquals(ServiceRecovery(lead, emptyList()), recovery)
    }
}
