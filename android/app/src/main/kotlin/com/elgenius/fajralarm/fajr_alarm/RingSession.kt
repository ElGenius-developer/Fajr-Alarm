package com.elgenius.fajralarm.fajr_alarm

/**
 * The life of one medium or light occurrence after its first ring. Exactly one follow-up alarm is
 * armed for it at any time ([followUpAt]); it either rings again or closes the occurrence as
 * missed, so nothing depends on this process staying alive.
 */
data class RingSession(
    val prayer: String,
    val scheduledAtEpochMillis: Long,
    val strictness: String,
    val ringsUsed: Int,
    /** 0 while silent. */
    val ringStartedAtEpochMillis: Long,
    val followUpAtEpochMillis: Long,
    val followUpRings: Boolean,
    val inChallenge: Boolean = false,
) {
    val key: OccurrenceKey
        get() = OccurrenceKey(prayer, scheduledAtEpochMillis, false)

    val occurrence: Occurrence
        get() = Occurrence(prayer, scheduledAtEpochMillis, strictness)
}

/** Either the session goes on, or it finished with [outcome]. */
data class SessionStep(val session: RingSession?, val outcome: String? = null)

data class FinishedRecord(
    val prayer: String,
    val scheduledAtEpochMillis: Long,
    val outcome: String,
    val atEpochMillis: Long,
)

object Strictness {
    const val STRICT = "strict"
    const val MEDIUM = "medium"
    const val LIGHT = "light"

    fun isStrict(value: String) = value != MEDIUM && value != LIGHT
}

/** FR-8.1 and FR-8.2. */
object RingSessionPolicy {
    const val RING_GAP_MS = 5 * 60 * 1_000L
    const val MEDIUM_RING_MS = 60 * 1_000L
    const val LIGHT_RING_MS = 5 * 60 * 1_000L
    const val MEDIUM_MAX_RINGS = 3
    const val MISSED = "missed"
    const val STOPPED = "stopped"

    fun ringDurationMillis(strictness: String): Long =
        if (strictness == Strictness.LIGHT) LIGHT_RING_MS else MEDIUM_RING_MS

    private fun isLight(session: RingSession) = session.strictness == Strictness.LIGHT

    private fun hasRingLeft(session: RingSession) = isLight(session) || session.ringsUsed < MEDIUM_MAX_RINGS

    fun canSnooze(session: RingSession): Boolean = hasRingLeft(session)

    fun ring(previous: RingSession?, occurrence: Occurrence, nowEpochMillis: Long): RingSession {
        val used = (previous?.ringsUsed ?: 0) + 1
        val another = occurrence.strictness != Strictness.LIGHT && used < MEDIUM_MAX_RINGS
        val followUp = nowEpochMillis +
            if (another) RING_GAP_MS else ringDurationMillis(occurrence.strictness)
        return RingSession(
            prayer = occurrence.prayer,
            scheduledAtEpochMillis = occurrence.scheduledAtEpochMillis,
            strictness = occurrence.strictness,
            ringsUsed = used,
            ringStartedAtEpochMillis = nowEpochMillis,
            followUpAtEpochMillis = followUp,
            followUpRings = another,
        )
    }

    fun snooze(session: RingSession, nowEpochMillis: Long): SessionStep =
        if (!canSnooze(session)) SessionStep(session)
        else SessionStep(ringAgainAt(session, nowEpochMillis + RING_GAP_MS))

    /** Stop ends a light alarm; on a medium one it only silences the current ring. */
    fun stop(session: RingSession): SessionStep = when {
        isLight(session) -> SessionStep(null, STOPPED)
        !hasRingLeft(session) -> SessionStep(null, MISSED)
        else -> SessionStep(session.copy(ringStartedAtEpochMillis = 0L))
    }

    /** The challenge screen is open: silent, but armed in case the app dies. */
    fun hold(session: RingSession, nowEpochMillis: Long): SessionStep = SessionStep(
        session.copy(
            ringStartedAtEpochMillis = 0L,
            followUpAtEpochMillis = nowEpochMillis + RING_GAP_MS,
            followUpRings = hasRingLeft(session),
            inChallenge = true,
        ),
    )

    fun leave(session: RingSession, nowEpochMillis: Long): SessionStep = when {
        !session.inChallenge -> SessionStep(session)
        !hasRingLeft(session) -> SessionStep(null, MISSED)
        else -> SessionStep(ringAgainAt(session, nowEpochMillis + RING_GAP_MS))
    }

    fun followUp(session: RingSession, nowEpochMillis: Long): SessionStep =
        if (session.followUpRings) SessionStep(ring(session, session.occurrence, nowEpochMillis))
        else SessionStep(null, MISSED)

    /**
     * After a reboot: a ring that was cut off starts again without being counted twice, a waiting
     * session keeps its time, and one overdue by more than the boot grace is missed.
     */
    fun restore(session: RingSession, nowEpochMillis: Long): SessionStep {
        val cutOff = session.ringStartedAtEpochMillis > 0L &&
            nowEpochMillis - session.ringStartedAtEpochMillis < ringDurationMillis(session.strictness)
        val soon = nowEpochMillis + BootRestorePolicy.OVERDUE_RING_DELAY_MS
        return when {
            cutOff -> SessionStep(ringAgainAt(session.copy(ringsUsed = session.ringsUsed - 1), soon))
            session.followUpAtEpochMillis > nowEpochMillis ->
                SessionStep(session.copy(ringStartedAtEpochMillis = 0L))
            session.followUpRings &&
                nowEpochMillis - session.followUpAtEpochMillis < BootRestorePolicy.STALE_GRACE_MS ->
                SessionStep(ringAgainAt(session, soon))
            else -> SessionStep(null, MISSED)
        }
    }

    private fun ringAgainAt(session: RingSession, atEpochMillis: Long) = session.copy(
        ringStartedAtEpochMillis = 0L,
        followUpAtEpochMillis = atEpochMillis,
        followUpRings = true,
        inChallenge = false,
    )
}
