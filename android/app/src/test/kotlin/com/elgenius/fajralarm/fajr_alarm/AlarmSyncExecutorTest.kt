package com.elgenius.fajralarm.fajr_alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class AlarmSyncExecutorTest {
    private val now = 10_000_000L
    private val minute = 60_000L

    private fun alarm(prayer: String, at: Long) = Occurrence(prayer, at, "strict")

    private class FakeRegistrar(private val failFor: String? = null) : TriggerRegistrar {
        val calls = mutableListOf<String>()

        override fun register(occurrence: Occurrence) {
            if (occurrence.prayer == failFor) throw SecurityException("denied")
            calls += "register ${occurrence.prayer}"
        }

        override fun cancel(occurrence: Occurrence) {
            calls += "cancel ${occurrence.prayer}"
        }
    }

    private var saved: List<Occurrence> = emptyList()

    private fun sync(desired: List<Occurrence>, stored: List<Occurrence>, registrar: TriggerRegistrar) =
        AlarmSyncExecutor.run(desired, stored, emptySet(), now, registrar) { saved = it }

    @Test
    fun keptAlarmIsRegisteredAgainSoADroppedOneComesBack() {
        val fajr = alarm("fajr", now + minute)
        val registrar = FakeRegistrar()

        val outcome = sync(listOf(fajr), listOf(fajr), registrar)

        assertEquals(listOf("register fajr"), registrar.calls)
        assertEquals(SyncOutcome(requested = 1, scheduled = 0, kept = 1, removed = 0), outcome)
    }

    @Test
    fun registersNearestFirstAndRemovesOnlyAfterwards() {
        val kept = alarm("asr", now + 2 * minute)
        val added = alarm("dhuhr", now + minute)
        val unwanted = alarm("isha", now + 3 * minute)
        val registrar = FakeRegistrar()

        sync(listOf(kept, added), listOf(kept, unwanted), registrar)

        assertEquals(listOf("register dhuhr", "register asr", "cancel isha"), registrar.calls)
        assertEquals(listOf(kept, added), saved)
    }

    @Test
    fun failureRegisteringAKeptAlarmRemovesNothing() {
        val kept = alarm("asr", now + 2 * minute)
        val added = alarm("dhuhr", now + minute)
        val unwanted = alarm("isha", now + 3 * minute)
        val registrar = FakeRegistrar(failFor = "asr")

        val failure = assertThrows(SyncFailedException::class.java) {
            sync(listOf(kept, added), listOf(kept, unwanted), registrar)
        }

        assertEquals(1, failure.scheduledCount)
        assertEquals(listOf("register dhuhr"), registrar.calls)
        assertEquals(listOf(kept, unwanted, added), saved)
    }

    @Test
    fun dueButUndeliveredAlarmIsNeitherCancelledNorForgotten() {
        val due = alarm("fajr", now - 500)
        val registrar = FakeRegistrar()

        sync(emptyList(), listOf(due), registrar)

        assertTrue(registrar.calls.isEmpty())
        assertEquals(listOf(due), saved)
    }

    @Test
    fun storedEntryIsForgottenOncePastTheStaleLimit() {
        val stale = alarm("fajr", now - BootRestorePolicy.STALE_GRACE_MS)

        sync(emptyList(), listOf(stale), FakeRegistrar())

        assertTrue(saved.isEmpty())
    }
}
