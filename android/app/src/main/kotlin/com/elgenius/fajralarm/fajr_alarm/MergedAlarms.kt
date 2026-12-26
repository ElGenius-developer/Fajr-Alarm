package com.elgenius.fajralarm.fajr_alarm

import android.content.Context

/**
 * [ring] is the lead that has to start sounding now, if any. [successor] took over from the member
 * as lead, so whatever was sounding for the member goes on under its name.
 */
data class Absorbed(val ring: Occurrence?, val successor: Occurrence? = null)

/** Applies [MergePolicy] to the stored alarms. */
object MergedAlarms {
    fun due(context: Context, nowEpochMillis: Long): List<Occurrence> = MergePolicy.due(
        ringing = ringingNow(),
        sessions = AlarmStorage.sessions(context),
        snoozes = AlarmStorage.snoozes(context),
        started = AlarmStorage.started(context),
        entries = AlarmStorage.merges(context),
        nowEpochMillis = nowEpochMillis,
    )

    /** Merges a real occurrence that just fired with what is already due. */
    fun onFired(context: Context, occurrence: Occurrence, nowEpochMillis: Long): MergeDecision =
        synchronized(AlarmStorage.lock) {
            val decision = MergePolicy.onFired(
                newcomer = occurrence,
                due = due(context, nowEpochMillis),
                open = MergePolicy.openChallenge(AlarmStorage.sessions(context), nowEpochMillis)?.occurrence,
                entries = AlarmStorage.merges(context),
            )
            if (decision !is MergeDecision.Silent) {
                // Its lead is gone, so an old membership must not finish it later.
                AlarmStorage.updateMerges(context) { current -> current.filter { it.member.key != occurrence.key } }
            }
            when (decision) {
                is MergeDecision.Alone -> Unit
                is MergeDecision.Silent -> join(context, listOf(occurrence), decision.lead, nowEpochMillis)
                is MergeDecision.Ring -> {
                    prepareLead(context, decision.lead, nowEpochMillis)
                    join(context, decision.members, decision.lead, nowEpochMillis)
                }
            }
            decision
        }

    /** The app's own merge. Null when nothing changed, so the member keeps ringing by itself. */
    fun absorb(context: Context, member: Occurrence, lead: OccurrenceKey, nowEpochMillis: Long): Absorbed? =
        synchronized(AlarmStorage.lock) {
            // Cancelling something still ahead would leave that prayer silent.
            if (member.key == lead || member.scheduledAtEpochMillis > nowEpochMillis) return null
            val entries = AlarmStorage.merges(context)
            val due = due(context, nowEpochMillis)
            if (MergePolicy.leadOf(entries, lead) == member.key) {
                val oldLead = due.firstOrNull { it.key == member.key } ?: return null
                val promoted = entries.first { it.member.key == lead }.member
                val ring = handOver(context, oldLead, promoted, nowEpochMillis)
                return Absorbed(ring, successor = promoted)
            }
            val target = due.firstOrNull { it.key == lead } ?: return null
            if (!isKnown(context, entries, member.key)) return null
            // Silencing the member must not leave a strict lead with nothing left to ring it.
            val wouldFallSilent = ringingNow()?.key == member.key && Strictness.isStrict(target.strictness) &&
                pendingSnooze(context, target.key, nowEpochMillis) == null
            join(context, listOf(member), target, nowEpochMillis)
            Absorbed(ring = target.takeIf { wouldFallSilent })
        }

    fun finishWithLead(context: Context, lead: OccurrenceKey, outcome: String, nowEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            record(context, MergePolicy.finish(AlarmStorage.merges(context), lead, outcome, nowEpochMillis))
        }
    }

    fun expire(context: Context, nowEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            record(context, MergePolicy.expire(AlarmStorage.merges(context), nowEpochMillis))
        }
    }

    fun isMember(context: Context, member: OccurrenceKey, lead: OccurrenceKey): Boolean =
        MergePolicy.leadOf(AlarmStorage.merges(context), member) == lead

    fun keepsAppMute(context: Context, ringing: OccurrenceKey, lead: OccurrenceKey): Boolean =
        MergePolicy.keepsAppMute(
            ringing,
            lead,
            AlarmStorage.merges(context),
            appInFront = PendingTriggers.queue.appInFront != null,
        )

    fun blockingChallenge(context: Context, occurrence: Occurrence, nowEpochMillis: Long): OccurrenceKey? =
        MergePolicy.blockingChallenge(occurrence, AlarmStorage.sessions(context), nowEpochMillis)?.key

    fun groupPrayers(context: Context, lead: Occurrence): List<String> =
        MergePolicy.groupPrayers(AlarmStorage.merges(context), lead)

    private fun ringingNow(): Occurrence? =
        AlarmForegroundService.currentOccurrence().takeIf { AlarmForegroundService.isRinging }

    private fun prepareLead(context: Context, lead: Occurrence, nowEpochMillis: Long) {
        AlarmScheduler.spendSnooze(context, lead.key, nowEpochMillis)
        if (Strictness.isStrict(lead.strictness)) {
            AlarmScheduler.markStarted(context, lead, nowEpochMillis)
        } else {
            RingSessions.restart(context, lead, nowEpochMillis)
        }
    }

    private fun join(context: Context, members: List<Occurrence>, lead: Occurrence, nowEpochMillis: Long) {
        AlarmStorage.updateMerges(context) { current ->
            members.fold(current) { entries, member -> MergePolicy.absorb(entries, member, lead.key) }
        }
        members.forEach { AlarmScheduler.cancelRings(context, it, nowEpochMillis) }
    }

    /** Swaps the roles; the new lead is armed before the old one loses its rings. */
    private fun handOver(
        context: Context,
        oldLead: Occurrence,
        newLead: Occurrence,
        nowEpochMillis: Long,
    ): Occurrence? {
        val snooze = pendingSnooze(context, oldLead.key, nowEpochMillis)
        val isStrict = Strictness.isStrict(newLead.strictness)
        if (!isStrict) {
            val previous = RingSessions.find(context, oldLead.key)
            RingSessions.keep(context, MergePolicy.handOver(previous, newLead, nowEpochMillis), nowEpochMillis)
        } else {
            AlarmScheduler.markStarted(context, newLead, nowEpochMillis)
            snooze?.let {
                val moved = it.copy(
                    prayer = newLead.prayer,
                    occurrenceAtEpochMillis = newLead.scheduledAtEpochMillis,
                    strictness = newLead.strictness,
                )
                AlarmScheduler.scheduleSnooze(context, moved, nowEpochMillis)
            }
        }
        join(context, listOf(oldLead), newLead, nowEpochMillis)
        return newLead.takeIf { isStrict && snooze == null }
    }

    private fun pendingSnooze(context: Context, key: OccurrenceKey, nowEpochMillis: Long): SnoozeRecord? =
        AlarmStorage.snoozes(context).firstOrNull {
            it.occurrenceKey == key && it.isSessionActive(nowEpochMillis) && it.dueAtEpochMillis > nowEpochMillis
        }

    private fun isKnown(context: Context, entries: List<MergeEntry>, key: OccurrenceKey): Boolean =
        entries.any { it.member.key == key || it.lead == key } ||
            ringingNow()?.key == key ||
            AlarmStorage.sessions(context).any { it.key == key } ||
            AlarmStorage.snoozes(context).any { it.occurrenceKey == key } ||
            (AlarmStorage.started(context) + AlarmStorage.scheduled(context)).any { it.key == key }

    private fun record(context: Context, finished: FinishedMembers) {
        AlarmStorage.updateMerges(context) { finished.entries }
        if (finished.records.isNotEmpty()) {
            AlarmStorage.updateFinished(context) { it + finished.records }
        }
    }
}
