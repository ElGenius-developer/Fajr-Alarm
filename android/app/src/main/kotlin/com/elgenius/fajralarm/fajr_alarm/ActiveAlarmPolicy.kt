package com.elgenius.fajralarm.fajr_alarm

/** The occurrences the app shows as due, as the maps Dart reads. */
object ActiveAlarmPolicy {
    /** A strict alarm nobody answered this long is missed (its Fajr is settled by the ledger). */
    const val UNANSWERED_AFTER_MS = 12 * 60 * 60 * 1_000L

    fun active(
        ringing: Occurrence?,
        sessions: List<RingSession>,
        snoozes: List<SnoozeRecord>,
        nowEpochMillis: Long,
        prayer: String? = null,
        entries: List<MergeEntry> = emptyList(),
    ): Map<String, Any>? {
        val members = entries.map { it.member.key }.toSet()
        val own = current(
            ringing?.takeIf { it.key !in members && (prayer == null || it.prayer == prayer) },
            sessions.filter { it.key !in members && (prayer == null || it.prayer == prayer) },
            snoozes.filter { it.occurrenceKey !in members && (prayer == null || it.prayer == prayer) },
            nowEpochMillis,
        )
        if (own != null) {
            val merged = MergePolicy.membersOf(entries, own.occurrence.key)
            return describe(own, snoozes, merged, nowEpochMillis)
        }
        val entry = entries.filter { it.member.prayer == prayer }
            .maxByOrNull { it.member.scheduledAtEpochMillis }
            ?: return null
        val lead = statusOf(entry.lead, ringing, sessions, snoozes, nowEpochMillis)
        val snoozeUsed = isSnoozeUsed(entry.lead, snoozes, nowEpochMillis)
        return map(entry.member, lead, snoozeUsed, emptyList())
    }

    /** Every due occurrence that is not a member, oldest first. */
    fun all(
        ringing: Occurrence?,
        sessions: List<RingSession>,
        snoozes: List<SnoozeRecord>,
        started: List<Occurrence>,
        entries: List<MergeEntry>,
        nowEpochMillis: Long,
    ): List<Map<String, Any>> {
        val testArms = listOfNotNull(ringing?.takeIf { it.isDryRun }) + snoozes
            .filter { it.isDryRun && it.isSessionActive(nowEpochMillis) && it.dueAtEpochMillis > nowEpochMillis }
            .map { it.occurrence }
        val due = MergePolicy.due(ringing, sessions, snoozes, started, entries, nowEpochMillis)
        return (due + testArms.distinctBy { it.key })
            .sortedBy { it.scheduledAtEpochMillis }
            .map {
                val status = statusOf(it.key, ringing, sessions, snoozes, nowEpochMillis).copy(occurrence = it)
                describe(status, snoozes, MergePolicy.membersOf(entries, it.key), nowEpochMillis)
            }
    }

    private data class Status(
        val occurrence: Occurrence,
        val state: String,
        val nextRingAt: Long?,
        val ringsUsed: Int,
    )

    private fun current(
        ringing: Occurrence?,
        sessions: List<RingSession>,
        snoozes: List<SnoozeRecord>,
        nowEpochMillis: Long,
    ): Status? {
        if (ringing != null && Strictness.isStrict(ringing.strictness)) return Status(ringing, "ringing", null, 1)
        val session = sessions.maxWithOrNull(
            compareBy<RingSession>({ it.ringStartedAtEpochMillis > 0L }, { it.inChallenge })
                .thenBy { it.scheduledAtEpochMillis },
        )
        if (session != null) return statusOf(session, nowEpochMillis)
        return snoozes
            .filter { it.isSessionActive(nowEpochMillis) && it.dueAtEpochMillis > nowEpochMillis }
            .maxByOrNull { it.occurrenceAtEpochMillis }
            ?.let { Status(it.occurrence, "snoozed", it.dueAtEpochMillis, 1) }
    }

    /** A due occurrence that neither sounds nor waits for a time is still ringing to the app. */
    private fun statusOf(
        key: OccurrenceKey,
        ringing: Occurrence?,
        sessions: List<RingSession>,
        snoozes: List<SnoozeRecord>,
        nowEpochMillis: Long,
    ): Status = current(
        ringing?.takeIf { it.key == key },
        sessions.filter { it.key == key },
        snoozes.filter { it.occurrenceKey == key },
        nowEpochMillis,
    ) ?: Status(Occurrence(key.prayer, key.scheduledAtEpochMillis, Strictness.STRICT, key.isDryRun), "ringing", null, 1)

    private fun statusOf(session: RingSession, nowEpochMillis: Long): Status {
        val isRinging = session.ringStartedAtEpochMillis > 0L &&
            nowEpochMillis - session.ringStartedAtEpochMillis <
            RingSessionPolicy.ringDurationMillis(session.strictness)
        val state = when {
            isRinging -> "ringing"
            session.inChallenge -> "challenge"
            else -> "snoozed"
        }
        val next = session.followUpAtEpochMillis.takeIf { state == "snoozed" && session.followUpRings }
        return Status(session.occurrence, state, next, session.ringsUsed)
    }

    private fun describe(
        status: Status,
        snoozes: List<SnoozeRecord>,
        merged: List<Occurrence>,
        nowEpochMillis: Long,
    ) = map(status.occurrence, status, isSnoozeUsed(status.occurrence.key, snoozes, nowEpochMillis), merged)

    private fun isSnoozeUsed(key: OccurrenceKey, snoozes: List<SnoozeRecord>, nowEpochMillis: Long) =
        SnoozePolicy.isUsed(snoozes, nowEpochMillis, key.prayer, key.scheduledAtEpochMillis, key.isDryRun)

    fun unanswered(started: List<Occurrence>, nowEpochMillis: Long): List<Occurrence> = started.filter {
        !it.isDryRun && Strictness.isStrict(it.strictness) && it.prayer != AlarmDefaults.PRAYER &&
            nowEpochMillis - it.scheduledAtEpochMillis >= UNANSWERED_AFTER_MS
    }

    private fun map(occurrence: Occurrence, status: Status, snoozeUsed: Boolean, merged: List<Occurrence>) =
        buildMap<String, Any> {
            put("prayer", occurrence.prayer)
            put("scheduledAtEpochMillis", occurrence.scheduledAtEpochMillis)
            put("strictness", occurrence.strictness)
            put("state", status.state)
            put("ringsUsed", status.ringsUsed)
            put("isDryRun", occurrence.isDryRun)
            status.nextRingAt?.let { put("nextRingAtEpochMillis", it) }
            put("snoozeUsed", snoozeUsed)
            put(
                "merged",
                merged.map {
                    mapOf(
                        "prayer" to it.prayer,
                        "scheduledAtEpochMillis" to it.scheduledAtEpochMillis,
                        "strictness" to it.strictness,
                    )
                },
            )
        }
}
