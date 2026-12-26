package com.elgenius.fajralarm.fajr_alarm

data class ServiceRecovery(val ringing: Occurrence, val waiting: List<Occurrence>)

/**
 * What a sticky restart (no intent) should ring: the latest started occurrence that was never
 * ended, with the other recent ones queued behind it. Only when nothing is recorded does it fall
 * back to a real Fajr alarm, so it is never silent.
 */
object ServiceRecoveryPolicy {
    fun recover(
        started: List<Occurrence>,
        nowEpochMillis: Long,
        members: Set<OccurrenceKey> = emptySet(),
    ): ServiceRecovery {
        val newestFirst = started.filter { Strictness.isStrict(it.strictness) && it.key !in members }
            .sortedByDescending { it.scheduledAtEpochMillis }
        val ringing = newestFirst.firstOrNull()
            ?: Occurrence(AlarmDefaults.PRAYER, nowEpochMillis, AlarmDefaults.STRICTNESS)
        val waiting = newestFirst.drop(1)
            .filter { nowEpochMillis - it.scheduledAtEpochMillis < SnoozeRecord.SNOOZE_SESSION_MS }
        return ServiceRecovery(ringing, waiting)
    }
}
