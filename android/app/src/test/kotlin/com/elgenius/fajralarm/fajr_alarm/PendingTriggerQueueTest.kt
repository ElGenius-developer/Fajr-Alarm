package com.elgenius.fajralarm.fajr_alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Test

class PendingTriggerQueueTest {
    private fun payload(prayer: String, at: Long) = TriggerPayload(false, false, prayer, at, "strict")

    @Test
    fun triggersComeOutOldestFirst() {
        val queue = PendingTriggerQueue()
        queue.enqueue(payload("fajr", 1))
        queue.enqueue(payload("dhuhr", 2))

        assertEquals("fajr", queue.poll()?.prayer)
        assertEquals("dhuhr", queue.poll()?.prayer)
        assertNull(queue.poll())
    }

    @Test
    fun sameOccurrenceIsNotQueuedTwice() {
        val queue = PendingTriggerQueue()
        queue.enqueue(payload("fajr", 1))

        assertFalse(queue.enqueue(payload("fajr", 1)))
        assertEquals(1, queue.size())
    }

    @Test
    fun payloadMapCarriesEveryContractKey() {
        val map = payload("asr", 7).toMap()

        assertEquals(
            setOf("isDryRun", "snoozeUsed", "prayer", "scheduledAtEpochMillis", "strictness"),
            map.keys,
        )
    }
}
