package com.elgenius.fajralarm.fajr_alarm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AlarmStateCodecTest {
    @Test
    fun occurrencesSurviveARoundTrip() {
        val items = listOf(
            Occurrence("fajr", 100L, "strict"),
            Occurrence("isha", 200L, "light", isDryRun = true),
        )

        assertEquals(items, AlarmStateCodec.decodeOccurrences(AlarmStateCodec.encodeOccurrences(items)))
    }

    @Test
    fun snoozesSurviveARoundTrip() {
        val items = listOf(SnoozeRecord("fajr", 100L, "strict", false, 500L, 300L))

        assertEquals(items, AlarmStateCodec.decodeSnoozes(AlarmStateCodec.encodeSnoozes(items)))
    }

    @Test
    fun corruptJsonYieldsAnEmptyListInsteadOfCrashing() {
        assertTrue(AlarmStateCodec.decodeOccurrences("{not json").isEmpty())
        assertTrue(AlarmStateCodec.decodeOccurrences(null).isEmpty())
    }

    @Test
    fun oneUnreadableEntryDoesNotLoseTheOthers() {
        val raw = """[{"prayer":"fajr","scheduledAt":1,"strictness":"strict"},{"prayer":"asr"}]"""

        assertEquals(listOf(Occurrence("fajr", 1L, "strict")), AlarmStateCodec.decodeOccurrences(raw))
    }

    @Test
    fun legacyScheduledAlarmBecomesAFajrStrictOccurrence() {
        val migrated = LegacyMigration.migrate(LegacyAlarmState(900L, false, null, null, false))

        assertEquals(Occurrence("fajr", 900L, "strict", false), migrated.scheduled)
        assertNull(migrated.snooze)
    }

    @Test
    fun legacyDryRunFlagIsPreserved() {
        val migrated = LegacyMigration.migrate(LegacyAlarmState(900L, true, null, null, false))

        assertTrue(migrated.scheduled!!.isDryRun)
    }

    @Test
    fun legacySnoozeKeepsItsFirstSnoozeTimeAndDueTime() {
        val migrated = LegacyMigration.migrate(LegacyAlarmState(900L, false, 950L, 1_250L, false))

        val snooze = migrated.snooze
        assertNotNull(snooze)
        assertEquals(900L, snooze!!.occurrenceAtEpochMillis)
        assertEquals(950L, snooze.firstSnoozedAtEpochMillis)
        assertEquals(1_250L, snooze.dueAtEpochMillis)
    }

    @Test
    fun legacyStateWithoutAnyValuesMigratesToNothing() {
        val migrated = LegacyMigration.migrate(LegacyAlarmState(null, false, null, null, false))

        assertNull(migrated.scheduled)
        assertNull(migrated.snooze)
    }

    @Test
    fun secondSnoozeKeepsTheSessionStartOfTheFirst() {
        val first = SnoozeRecord("fajr", 100L, "strict", false, 400L, 300L)
        val again = first.copy(dueAtEpochMillis = 900L, firstSnoozedAtEpochMillis = 700L)

        val merged = SnoozePolicy.upsert(listOf(first), again, nowEpochMillis = 700L)

        assertEquals(1, merged.size)
        assertEquals(300L, merged.single().firstSnoozedAtEpochMillis)
        assertEquals(900L, merged.single().dueAtEpochMillis)
    }

    @Test
    fun snoozeOfAnotherPrayerDoesNotCountAsUsed() {
        val snooze = SnoozeRecord("fajr", 100L, "strict", false, 400L, 300L)

        assertTrue(SnoozePolicy.isUsed(listOf(snooze), 500L, "fajr", 100L, false))
        assertFalse(SnoozePolicy.isUsed(listOf(snooze), 500L, "dhuhr", 100L, false))
    }

    @Test
    fun snoozeOlderThanTheSessionIsNotUsed() {
        val snooze = SnoozeRecord("fajr", 100L, "strict", false, 400L, 300L)
        val later = 300L + SnoozeRecord.SNOOZE_SESSION_MS

        assertFalse(SnoozePolicy.isUsed(listOf(snooze), later, "fajr", 100L, false))
    }

    @Test
    fun legacyAlarmThatFiredLongAgoIsNotRungAgain() {
        val now = 100_000_000L
        val firedAt = now - BootRestorePolicy.STALE_GRACE_MS

        assertEquals(null, LegacyMigration.triggerAt(firedAt, now, legacyPending = true))
    }

    @Test
    fun mergedAlarmsSurviveARoundTrip() {
        val entries = listOf(MergeEntry(OccurrenceKey("asr", 200L, false), Occurrence("dhuhr", 100L, "light")))

        assertEquals(entries, AlarmStateCodec.decodeMerges(AlarmStateCodec.encodeMerges(entries)))
    }

    @Test
    fun dataStoredBeforeMergingHasNoMergedAlarms() {
        assertTrue(AlarmStateCodec.decodeMerges(null).isEmpty())
    }
}
