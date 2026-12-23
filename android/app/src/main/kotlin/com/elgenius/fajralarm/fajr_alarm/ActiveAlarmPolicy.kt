package com.elgenius.fajralarm.fajr_alarm

/** The one occurrence the app shows as active, as the map Dart reads. */
object ActiveAlarmPolicy {
    /** A strict alarm nobody answered this long is missed (its Fajr is settled by the ledger). */
    const val UNANSWERED_AFTER_MS = 12 * 60 * 60 * 1_000L

    fun active(
        ringing: Occurrence?,
        sessions: List<RingSession>,
        snoozes: List<SnoozeRecord>,
        nowEpochMillis: Long,
        prayer: String? = null,
    ): Map<String, Any>? {
        if (prayer != null) {
            return active(
                ringing?.takeIf { it.prayer == prayer },
                sessions.filter { it.prayer == prayer },
                snoozes.filter { it.prayer == prayer },
                nowEpochMillis,
            )
        }
        val session = sessions.maxWithOrNull(
            compareBy<RingSession>({ it.ringStartedAtEpochMillis > 0L }, { it.inChallenge })
                .thenBy { it.scheduledAtEpochMillis },
        )
        if (ringing != null && Strictness.isStrict(ringing.strictness)) {
            return map(ringing, "ringing", null, 1)
        }
        if (session != null) {
            val isRinging = session.ringStartedAtEpochMillis > 0L &&
                nowEpochMillis - session.ringStartedAtEpochMillis <
                RingSessionPolicy.ringDurationMillis(session.strictness)
            val state = when {
                isRinging -> "ringing"
                session.inChallenge -> "challenge"
                else -> "snoozed"
            }
            val next = session.followUpAtEpochMillis.takeIf { state == "snoozed" && session.followUpRings }
            return map(session.occurrence, state, next, session.ringsUsed)
        }
        val snooze = snoozes
            .filter { it.isSessionActive(nowEpochMillis) && it.dueAtEpochMillis > nowEpochMillis }
            .maxByOrNull { it.occurrenceAtEpochMillis }
            ?: return null
        val occurrence = Occurrence(snooze.prayer, snooze.occurrenceAtEpochMillis, snooze.strictness, snooze.isDryRun)
        return map(occurrence, "snoozed", snooze.dueAtEpochMillis, 1)
    }

    fun unanswered(started: List<Occurrence>, nowEpochMillis: Long): List<Occurrence> = started.filter {
        !it.isDryRun && Strictness.isStrict(it.strictness) && it.prayer != AlarmDefaults.PRAYER &&
            nowEpochMillis - it.scheduledAtEpochMillis >= UNANSWERED_AFTER_MS
    }

    private fun map(occurrence: Occurrence, state: String, nextRingAt: Long?, ringsUsed: Int) =
        buildMap<String, Any> {
            put("prayer", occurrence.prayer)
            put("scheduledAtEpochMillis", occurrence.scheduledAtEpochMillis)
            put("strictness", occurrence.strictness)
            put("state", state)
            put("ringsUsed", ringsUsed)
            put("isDryRun", occurrence.isDryRun)
            if (nextRingAt != null) put("nextRingAtEpochMillis", nextRingAt)
        }
}
