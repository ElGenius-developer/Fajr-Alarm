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

    @Test
    fun endingAPrayerDropsOnlyItsTriggers() {
        val queue = PendingTriggerQueue()
        queue.enqueue(TriggerPayload(false, false, "asr", 1L, "strict"))
        queue.enqueue(TriggerPayload(false, false, "maghrib", 2L, "strict"))

        queue.removeEnded("asr", isDryRun = false)

        assertEquals("maghrib", queue.poll()?.prayer)
        assertEquals(null, queue.poll())
    }

    @Test
    fun snoozeRingRefreshesTheWaitingTrigger() {
        val queue = PendingTriggerQueue()
        queue.enqueue(TriggerPayload(false, false, "fajr", 1L, "strict"))

        queue.enqueue(TriggerPayload(false, true, "fajr", 1L, "strict"))

        assertEquals(true, queue.poll()?.snoozeUsed)
        assertEquals(null, queue.poll())
    }

    @Test
    fun aFinishedOccurrenceLeavesTheQueue() {
        val queue = PendingTriggerQueue()
        queue.enqueue(TriggerPayload(false, false, "asr", 1L, "medium"))

        queue.remove(OccurrenceKey("asr", 1L, false))

        assertEquals(null, queue.poll())
    }

    private fun frontTrigger(isDryRun: Boolean = false) =
        TriggerPayload(isDryRun, false, "asr", 100L, "strict")

    @Test
    fun aTriggerTheAppInFrontTakesIsNotKeptForLater() {
        val queue = PendingTriggerQueue()
        queue.appInFront = TriggerReceiver { _, onDelivered -> onDelivered() }

        queue.offer(frontTrigger())

        assertEquals(0, queue.size())
    }

    @Test
    fun aTriggerTheAppDidNotTakeStaysQueued() {
        val queue = PendingTriggerQueue()
        queue.appInFront = TriggerReceiver { _, _ -> }

        queue.offer(frontTrigger())

        assertEquals(frontTrigger(), queue.poll())
    }

    @Test
    fun aTestArmIsNotPushedToTheAppInFront() {
        val queue = PendingTriggerQueue()
        val pushed = mutableListOf<TriggerPayload>()
        queue.appInFront = TriggerReceiver { payload, _ -> pushed += payload }

        queue.offer(frontTrigger(isDryRun = true))

        assertEquals(emptyList<TriggerPayload>(), pushed)
    }
}
