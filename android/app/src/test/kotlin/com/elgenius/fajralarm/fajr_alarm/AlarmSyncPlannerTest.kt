package com.elgenius.fajralarm.fajr_alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AlarmSyncPlannerTest {
    private val now = 1_000_000L

    private fun alarm(prayer: String, at: Long, strictness: String = "strict", dry: Boolean = false) =
        Occurrence(prayer, at, strictness, dry)

    @Test
    fun identicalFutureEntriesAreKeptWithoutRescheduling() {
        val existing = alarm("fajr", now + 100)
        val plan = AlarmSyncPlanner.plan(listOf(existing), listOf(existing), now)

        assertEquals(listOf(existing), plan.toKeep)
        assertTrue(plan.toAdd.isEmpty())
        assertTrue(plan.toRemove.isEmpty())
    }

    @Test
    fun missingFutureEntriesAreAddedNearestFirst() {
        val late = alarm("isha", now + 900)
        val early = alarm("fajr", now + 100)
        val plan = AlarmSyncPlanner.plan(listOf(late, early), emptyList(), now)

        assertEquals(listOf(early, late), plan.toAdd)
    }

    @Test
    fun entriesAtOrBeforeNowAreSkippedSilently() {
        val plan = AlarmSyncPlanner.plan(listOf(alarm("fajr", now), alarm("dhuhr", now - 5)), emptyList(), now)

        assertTrue(plan.toAdd.isEmpty())
        assertTrue(plan.toKeep.isEmpty())
    }

    @Test
    fun strictnessChangeReplacesOnlyThatEntry() {
        val old = alarm("fajr", now + 100, "strict")
        val changed = alarm("fajr", now + 100, "light")
        val other = alarm("dhuhr", now + 200)
        val plan = AlarmSyncPlanner.plan(listOf(changed, other), listOf(old, other), now)

        assertEquals(listOf(changed), plan.toAdd)
        assertEquals(listOf(other), plan.toKeep)
        assertTrue(plan.toRemove.isEmpty())
    }

    @Test
    fun registeredEntriesMissingFromTheListAreRemoved() {
        val stale = alarm("asr", now + 300)
        val wanted = alarm("fajr", now + 100)
        val plan = AlarmSyncPlanner.plan(listOf(wanted), listOf(wanted, stale), now)

        assertEquals(listOf(stale), plan.toRemove)
    }

    @Test
    fun emptyListRemovesEveryRealRegisteredEntry() {
        val registered = listOf(alarm("fajr", now + 100), alarm("isha", now + 200))
        val plan = AlarmSyncPlanner.plan(emptyList(), registered, now)

        assertEquals(registered, plan.toRemove)
    }

    @Test
    fun dryRunEntriesAreNeverRemoved() {
        val dryRun = alarm("fajr", now + 100, dry = true)
        val plan = AlarmSyncPlanner.plan(emptyList(), listOf(dryRun), now)

        assertTrue(plan.toRemove.isEmpty())
    }

    @Test
    fun startedEntriesAreNeverRemovedNorReAdded() {
        val started = alarm("fajr", now + 100)
        val plan = AlarmSyncPlanner.plan(emptyList(), listOf(started), now, started = setOf(started.key))
        val replan = AlarmSyncPlanner.plan(listOf(started), emptyList(), now, started = setOf(started.key))

        assertTrue(plan.toRemove.isEmpty())
        assertTrue(replan.toAdd.isEmpty())
    }

    @Test
    fun pastRegisteredEntryStillListedIsKeptNotLost() {
        val past = alarm("fajr", now - 10)
        val plan = AlarmSyncPlanner.plan(listOf(past), listOf(past), now)

        assertEquals(listOf(past), plan.toKeep)
        assertTrue(plan.toRemove.isEmpty())
    }

    @Test
    fun duplicateRequestedEntriesAreAddedOnce() {
        val entry = alarm("fajr", now + 100)
        val plan = AlarmSyncPlanner.plan(listOf(entry, entry), emptyList(), now)

        assertEquals(listOf(entry), plan.toAdd)
    }

    @Test
    fun runningTheSamePlanAgainAfterApplyingItChangesNothing() {
        val desired = listOf(alarm("fajr", now + 100), alarm("dhuhr", now + 200))
        val plan = AlarmSyncPlanner.plan(desired, emptyList(), now)
        val second = AlarmSyncPlanner.plan(desired, plan.toAdd, now)

        assertTrue(second.toAdd.isEmpty() && second.toRemove.isEmpty())
        assertEquals(desired, second.toKeep)
    }

    @Test
    fun dueAlarmThatIsNoLongerListedIsNotRemoved() {
        val due = Occurrence("fajr", 1_000L, "strict")

        val plan = AlarmSyncPlanner.plan(emptyList(), listOf(due), nowEpochMillis = 1_000L)

        assertEquals(emptyList<Occurrence>(), plan.toRemove)
    }
}
