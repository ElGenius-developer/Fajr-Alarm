package com.elgenius.fajralarm.fajr_alarm

data class SnoozeRecord(
    val prayer: String,
    val occurrenceAtEpochMillis: Long,
    val strictness: String,
    val isDryRun: Boolean,
    val dueAtEpochMillis: Long,
    val firstSnoozedAtEpochMillis: Long,
) {
    val occurrenceKey: OccurrenceKey
        get() = OccurrenceKey(prayer, occurrenceAtEpochMillis, isDryRun)

    val occurrence: Occurrence
        get() = Occurrence(prayer, occurrenceAtEpochMillis, strictness, isDryRun)

    fun isSessionActive(nowEpochMillis: Long): Boolean =
        nowEpochMillis - firstSnoozedAtEpochMillis < SNOOZE_SESSION_MS

    companion object {
        /** A snooze older than this belongs to a previous prayer, not the one ringing now. */
        const val SNOOZE_SESSION_MS = 2 * 60 * 60 * 1_000L
    }
}

object SnoozePolicy {
    /** Keeps the first snooze time, so re-arming after a reboot doesn't extend the session. */
    fun upsert(records: List<SnoozeRecord>, snooze: SnoozeRecord, nowEpochMillis: Long): List<SnoozeRecord> {
        val previous = records.firstOrNull { it.occurrenceKey == snooze.occurrenceKey }
        val firstAt = previous?.firstSnoozedAtEpochMillis?.takeIf { it > 0L } ?: nowEpochMillis
        val merged = snooze.copy(firstSnoozedAtEpochMillis = firstAt)
        return records.filter { it.occurrenceKey != snooze.occurrenceKey } + merged
    }

    /**
     * A legacy payload without a matching occurrence time (a v1.0 snooze that fired after an update)
     * falls back to any active snooze of the same prayer.
     */
    fun isUsed(
        records: List<SnoozeRecord>,
        nowEpochMillis: Long,
        prayer: String,
        occurrenceAtEpochMillis: Long,
        isDryRun: Boolean,
    ): Boolean {
        val active = records.filter { it.isSessionActive(nowEpochMillis) && it.isDryRun == isDryRun }
        return active.any { it.prayer == prayer && it.occurrenceAtEpochMillis == occurrenceAtEpochMillis } ||
            active.any { it.prayer == prayer }
    }
}
