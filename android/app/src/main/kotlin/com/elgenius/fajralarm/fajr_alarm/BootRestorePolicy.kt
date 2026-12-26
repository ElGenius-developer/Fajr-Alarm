package com.elgenius.fajralarm.fajr_alarm

data class Registration(val occurrence: Occurrence, val triggerAtEpochMillis: Long)

data class RestoreDecision(
    val register: List<Registration>,
    val drop: List<Occurrence>,
)

/**
 * Decides what to do with the stored occurrences after a reboot or an app update.
 *
 * An occurrence still in the future is re-registered at its own time. An occurrence already
 * past due rings (re-registered to fire in about one second) only when it is less than
 * [STALE_GRACE_MS] (30 minutes) overdue, and at most one overdue occurrence rings: the most
 * recent due one. All other overdue ones are dropped, the Dart ledger settles them as missed at
 * day end. Overdue dry-run entries are always dropped. A phone switched on never fires several
 * stale alarms.
 *
 * Alarms that were ringing when the phone went off compete with the overdue ones under the same
 * rule; see [resumable].
 */
object BootRestorePolicy {
    const val STALE_GRACE_MS = 30 * 60 * 1_000L
    const val OVERDUE_RING_DELAY_MS = 1_000L

    /**
     * Started strict occurrences nobody ended. A snoozed one is left to its own snooze alarm,
     * medium and light ones to their sessions, and a merged member rings only through its lead.
     */
    fun resumable(
        started: List<Occurrence>,
        snoozes: List<SnoozeRecord>,
        nowEpochMillis: Long,
        sounding: OccurrenceKey? = null,
        members: Set<OccurrenceKey> = emptySet(),
    ): List<Occurrence> {
        val snoozed = snoozes.filter { it.isSessionActive(nowEpochMillis) }.map { it.occurrenceKey }.toSet()
        val excluded = snoozed + members + listOfNotNull(sounding)
        return started.filter { !it.isDryRun && Strictness.isStrict(it.strictness) && it.key !in excluded }
    }

    fun decide(
        stored: List<Occurrence>,
        nowEpochMillis: Long,
        ringing: List<Occurrence> = emptyList(),
        /** A merged lead is as recent as its newest member. */
        latestAt: (Occurrence) -> Long = { it.scheduledAtEpochMillis },
    ): RestoreDecision {
        val (future, overdue) = stored.partition { it.scheduledAtEpochMillis > nowEpochMillis }
        val ringNow = (overdue + ringing)
            .filter { !it.isDryRun && nowEpochMillis - latestAt(it) < STALE_GRACE_MS }
            .maxByOrNull(latestAt)

        val register = future
            .sortedBy { it.scheduledAtEpochMillis }
            .map { Registration(it, it.scheduledAtEpochMillis) }
            .let { list ->
                if (ringNow == null) list
                else listOf(Registration(ringNow, nowEpochMillis + OVERDUE_RING_DELAY_MS)) + list
            }
        return RestoreDecision(register, overdue.filter { it != ringNow })
    }
}
