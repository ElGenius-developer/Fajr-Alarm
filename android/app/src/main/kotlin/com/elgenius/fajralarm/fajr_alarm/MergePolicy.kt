package com.elgenius.fajralarm.fajr_alarm

/** [member] rings as part of the alarm of [lead] (FR-09). */
data class MergeEntry(val lead: OccurrenceKey, val member: Occurrence)

/** What a real occurrence that just came due does. */
sealed interface MergeDecision {
    /** Nothing to merge with: it rings as it would on its own. */
    data object Alone : MergeDecision

    /** It joins [lead] without a sound. */
    data class Silent(val lead: Occurrence) : MergeDecision

    /** [lead] rings now and [members] join it. */
    data class Ring(val lead: Occurrence, val members: List<Occurrence>) : MergeDecision
}

data class FinishedMembers(val entries: List<MergeEntry>, val records: List<FinishedRecord>)

object MergePolicy {
    /** The app renews a challenge hold every minute. */
    const val HOLD_FRESH_MS = 90_000L
    private const val WAITING_DUE_MS = 2 * 60 * 60 * 1_000L
    private const val MEMBER_EXPIRES_AFTER_MS = ActiveAlarmPolicy.UNANSWERED_AFTER_MS

    private val leadOrder = compareBy<Occurrence>(
        { isFajr(it) },
        { rank(it.strictness) },
        { it.scheduledAtEpochMillis },
    )

    fun lead(candidates: List<Occurrence>): Occurrence = candidates.maxWith(leadOrder)

    /** Everything real whose time came and that has not ended, members excluded. */
    fun due(
        ringing: Occurrence?,
        sessions: List<RingSession>,
        snoozes: List<SnoozeRecord>,
        started: List<Occurrence>,
        entries: List<MergeEntry>,
        nowEpochMillis: Long,
    ): List<Occurrence> {
        val sounding = listOfNotNull(ringing?.takeIf { Strictness.isStrict(it.strictness) })
        val snoozed = snoozes
            .filter { it.isSessionActive(nowEpochMillis) && it.dueAtEpochMillis > nowEpochMillis }
            .map { it.occurrence }
        val waiting = started.filter {
            Strictness.isStrict(it.strictness) && nowEpochMillis - it.scheduledAtEpochMillis < WAITING_DUE_MS
        }
        val members = entries.map { it.member.key }.toSet()
        return (sounding + sessions.map { it.occurrence } + snoozed + waiting)
            .filter { !it.isDryRun && it.key !in members }
            .distinctBy { it.key }
    }

    /** [open] is the alarm whose challenge is on screen (FR-9.2). */
    fun onFired(
        newcomer: Occurrence,
        due: List<Occurrence>,
        open: Occurrence?,
        entries: List<MergeEntry>,
    ): MergeDecision {
        val others = due.filter { it.key != newcomer.key }
        val ownLead = leadOf(entries, newcomer.key)?.let { key -> others.firstOrNull { it.key == key } }
        if (ownLead != null) {
            // Something still rang a member, so ring its lead unless that one is being answered.
            return if (open?.key == ownLead.key) {
                MergeDecision.Silent(ownLead)
            } else {
                MergeDecision.Ring(ownLead, listOf(newcomer))
            }
        }
        if (open == null || open.key == newcomer.key) return group(others + newcomer)
        if (joinsChallenge(newcomer, open)) return MergeDecision.Silent(open)
        return group(others.filter { it.key != open.key } + newcomer)
    }

    fun openChallenge(sessions: List<RingSession>, nowEpochMillis: Long): RingSession? =
        sessions.filter { isHoldFresh(it, nowEpochMillis) }.maxByOrNull { it.scheduledAtEpochMillis }

    fun isHoldFresh(session: RingSession, nowEpochMillis: Long): Boolean =
        session.inChallenge &&
            nowEpochMillis - (session.followUpAtEpochMillis - RingSessionPolicy.RING_GAP_MS) < HOLD_FRESH_MS

    /** The open challenge a strict [occurrence] has to wait behind without a sound, if any. */
    fun blockingChallenge(occurrence: Occurrence, sessions: List<RingSession>, nowEpochMillis: Long): RingSession? {
        if (occurrence.isDryRun || !Strictness.isStrict(occurrence.strictness)) return null
        return openChallenge(sessions, nowEpochMillis)
            ?.takeIf { it.key != occurrence.key && !joinsChallenge(occurrence, it.occurrence) }
    }

    /** The members of [member] move with it, so groups can never chain or form a cycle. */
    fun absorb(entries: List<MergeEntry>, member: Occurrence, lead: OccurrenceKey): List<MergeEntry> {
        if (member.key == lead) return entries
        return entries
            .filter { it.member.key != member.key && it.member.key != lead }
            .map { if (it.lead == member.key) it.copy(lead = lead) else it } + MergeEntry(lead, member)
    }

    fun leadOf(entries: List<MergeEntry>, member: OccurrenceKey): OccurrenceKey? =
        entries.firstOrNull { it.member.key == member }?.lead

    fun membersOf(entries: List<MergeEntry>, lead: OccurrenceKey): List<Occurrence> =
        entries.filter { it.lead == lead }.map { it.member }.sortedBy { it.scheduledAtEpochMillis }

    fun groupPrayers(entries: List<MergeEntry>, lead: Occurrence): List<String> =
        (membersOf(entries, lead.key) + lead).sortedBy { it.scheduledAtEpochMillis }.map { it.prayer }.distinct()

    fun latestAt(entries: List<MergeEntry>, lead: Occurrence): Long =
        (membersOf(entries, lead.key) + lead).maxOf { it.scheduledAtEpochMillis }

    /**
     * The app stops the sound before it says what it finished, which may be only a member. A merged
     * lead keeps ringing until it is ended or snoozed.
     */
    fun outlivesStop(
        ringing: Occurrence,
        entries: List<MergeEntry>,
        snoozes: List<SnoozeRecord>,
        nowEpochMillis: Long,
    ): Boolean = membersOf(entries, ringing.key).isNotEmpty() && snoozes.none {
        it.prayer == ringing.prayer && it.isDryRun == ringing.isDryRun && it.dueAtEpochMillis > nowEpochMillis
    }

    /** The challenge succeeded: the app records each occurrence itself, so nothing is recorded here. */
    fun end(entries: List<MergeEntry>, prayer: String): List<MergeEntry> =
        entries.filter { it.lead.prayer != prayer && it.member.prayer != prayer }

    /** Native code finished [lead] by itself, so its members finish with it. */
    fun finish(
        entries: List<MergeEntry>,
        lead: OccurrenceKey,
        outcome: String,
        nowEpochMillis: Long,
    ): FinishedMembers {
        val (finished, kept) = entries.partition { it.lead == lead }
        return FinishedMembers(kept, finished.map { record(it.member, outcome, nowEpochMillis) })
    }

    /** Members whose lead never ended. Fajr is settled by its own ledger. */
    fun expire(entries: List<MergeEntry>, nowEpochMillis: Long): FinishedMembers {
        val (expired, kept) = entries.partition {
            nowEpochMillis - it.member.scheduledAtEpochMillis >= MEMBER_EXPIRES_AFTER_MS
        }
        val records = expired.filter { !isFajr(it.member) }
            .map { record(it.member, RingSessionPolicy.MISSED, nowEpochMillis) }
        return FinishedMembers(kept, records)
    }

    /** A member that becomes the lead has no rings of its own left, so it takes over the old lead's. */
    fun handOver(previous: RingSession?, lead: Occurrence, nowEpochMillis: Long): RingSession {
        if (previous != null && previous.followUpAtEpochMillis > nowEpochMillis) {
            return previous.copy(
                prayer = lead.prayer,
                scheduledAtEpochMillis = lead.scheduledAtEpochMillis,
                strictness = lead.strictness,
            )
        }
        return RingSession(
            prayer = lead.prayer,
            scheduledAtEpochMillis = lead.scheduledAtEpochMillis,
            strictness = lead.strictness,
            ringsUsed = previous?.ringsUsed ?: 0,
            ringStartedAtEpochMillis = 0L,
            followUpAtEpochMillis = nowEpochMillis + RingSessionPolicy.RING_GAP_MS,
            followUpRings = true,
        )
    }

    /** An emergency hold follows the alarm to the lead that absorbed it, while a finger can be on it. */
    fun keepsAppMute(
        ringing: OccurrenceKey,
        lead: OccurrenceKey,
        entries: List<MergeEntry>,
        appInFront: Boolean,
    ): Boolean = appInFront && leadOf(entries, ringing) == lead

    private fun group(due: List<Occurrence>): MergeDecision {
        if (due.size < 2) return MergeDecision.Alone
        val lead = lead(due)
        return MergeDecision.Ring(lead, due.filter { it.key != lead.key })
    }

    private fun joinsChallenge(newcomer: Occurrence, open: Occurrence): Boolean =
        !(isFajr(newcomer) && !isFajr(open)) && rank(newcomer.strictness) <= rank(open.strictness)

    private fun record(member: Occurrence, outcome: String, nowEpochMillis: Long): FinishedRecord {
        val isLightMiss = member.strictness == Strictness.LIGHT && outcome == RingSessionPolicy.MISSED
        return FinishedRecord(
            member.prayer,
            member.scheduledAtEpochMillis,
            if (isLightMiss) RingSessionPolicy.STOPPED else outcome,
            nowEpochMillis,
        )
    }

    private fun isFajr(occurrence: Occurrence) = occurrence.prayer == AlarmDefaults.PRAYER

    private fun rank(strictness: String): Int = when (strictness) {
        Strictness.LIGHT -> 0
        Strictness.MEDIUM -> 1
        else -> 2
    }
}
