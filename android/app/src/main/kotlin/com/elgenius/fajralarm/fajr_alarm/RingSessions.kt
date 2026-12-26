package com.elgenius.fajralarm.fajr_alarm

import android.content.Context

/** Applies [RingSessionPolicy] to the stored sessions and arms their follow-up alarms. */
object RingSessions {
    /** Records a ring of a medium or light occurrence, on time or from its follow-up. */
    fun onAlarm(context: Context, occurrence: Occurrence, isFollowUp: Boolean, nowEpochMillis: Long): Boolean =
        synchronized(AlarmStorage.lock) {
            val existing = find(context, occurrence.key)
            val ringing = AlarmForegroundService.currentOccurrence()
            val isUnheard = AlarmForegroundService.isRinging && Strictness.isStrict(ringing.strictness) &&
                ringing.key != occurrence.key
            if (isUnheard && (!isFollowUp || existing?.followUpRings == true)) {
                store(context, occurrence.key, RingSessionPolicy.waitBehindStrict(existing, occurrence, nowEpochMillis), nowEpochMillis)
                return false
            }
            val step = when {
                !isFollowUp -> SessionStep(RingSessionPolicy.ring(existing, occurrence, nowEpochMillis))
                // A follow-up with no session belongs to an occurrence already finished.
                existing == null -> return false
                else -> RingSessionPolicy.followUp(existing, nowEpochMillis)
            }
            store(context, occurrence.key, step, nowEpochMillis)
            step.session != null
        }

    /** A lead brought forward by a merge counts its rings from one again. */
    fun restart(context: Context, occurrence: Occurrence, nowEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            AlarmStorage.updateSessions(context) { current -> current.filter { it.key != occurrence.key } }
            onAlarm(context, occurrence, isFollowUp = false, nowEpochMillis = nowEpochMillis)
        }
    }

    fun keep(context: Context, session: RingSession, nowEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            store(context, session.key, SessionStep(session), nowEpochMillis)
        }
    }

    /**
     * Runs one command on a session. False when there is no session (finished, or a strict
     * alarm), so the caller must leave the ringing alone.
     */
    fun apply(
        context: Context,
        prayer: String,
        scheduledAtEpochMillis: Long,
        nowEpochMillis: Long,
        command: (RingSession) -> SessionStep,
    ): Boolean = synchronized(AlarmStorage.lock) {
        val key = OccurrenceKey(prayer, scheduledAtEpochMillis, false)
        val session = find(context, key) ?: return false
        store(context, key, command(session), nowEpochMillis)
        true
    }

    fun find(context: Context, key: OccurrenceKey): RingSession? =
        AlarmStorage.sessions(context).firstOrNull { it.key == key }

    /** The challenge succeeded: the prayer's sessions end with no outcome of their own. */
    fun end(context: Context, prayer: String) {
        synchronized(AlarmStorage.lock) {
            AlarmStorage.sessions(context).filter { it.prayer == prayer }
                .forEach { AlarmScheduler.cancelFollowUp(context, it.occurrence) }
            AlarmStorage.updateSessions(context) { current -> current.filter { it.prayer != prayer } }
        }
    }

    fun clearAll(context: Context) {
        synchronized(AlarmStorage.lock) {
            AlarmStorage.sessions(context).forEach { AlarmScheduler.cancelFollowUp(context, it.occurrence) }
            AlarmStorage.updateSessions(context) { emptyList() }
        }
    }

    /** Arms the follow-ups again after the OS may have dropped them. */
    fun rearm(context: Context, nowEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            AlarmStorage.sessions(context).forEach {
                val lost = RingSessionPolicy.reconcile(it, nowEpochMillis)
                if (lost != null) {
                    store(context, it.key, lost, nowEpochMillis)
                } else if (it.followUpAtEpochMillis > nowEpochMillis) {
                    AlarmScheduler.registerFollowUp(context, it.occurrence, it.followUpAtEpochMillis)
                }
            }
        }
    }

    fun restoreAfterBoot(context: Context, nowEpochMillis: Long, sounding: OccurrenceKey?) {
        synchronized(AlarmStorage.lock) {
            AlarmStorage.sessions(context).forEach {
                store(context, it.key, RingSessionPolicy.restore(it, nowEpochMillis, sounding), nowEpochMillis)
            }
        }
    }

    /** Everything native code finished since the last call, for the history. */
    fun takeFinished(context: Context, nowEpochMillis: Long): List<FinishedRecord> =
        synchronized(AlarmStorage.lock) {
            sweepUnanswered(context, nowEpochMillis)
            val finished = AlarmStorage.finished(context)
            AlarmStorage.updateFinished(context) { emptyList() }
            finished
        }

    fun sweepUnanswered(context: Context, nowEpochMillis: Long) {
        finishUnanswered(context, nowEpochMillis)
        MergedAlarms.expire(context, nowEpochMillis)
    }

    private fun finishUnanswered(context: Context, nowEpochMillis: Long) {
        val unanswered = ActiveAlarmPolicy.unanswered(AlarmStorage.started(context), nowEpochMillis)
        if (unanswered.isEmpty()) return
        val keys = unanswered.map { it.key }.toSet()
        AlarmStorage.updateStarted(context, nowEpochMillis) { current -> current.filter { it.key !in keys } }
        AlarmStorage.updateFinished(context) { current ->
            current + unanswered.map {
                FinishedRecord(it.prayer, it.scheduledAtEpochMillis, RingSessionPolicy.MISSED, nowEpochMillis)
            }
        }
        keys.forEach { MergedAlarms.finishWithLead(context, it, RingSessionPolicy.MISSED, nowEpochMillis) }
    }

    private fun store(context: Context, key: OccurrenceKey, step: SessionStep, nowEpochMillis: Long) {
        val session = step.session
        AlarmStorage.updateSessions(context) { current ->
            current.filter { it.key != key } + listOfNotNull(session)
        }
        if (session != null) {
            AlarmScheduler.registerFollowUp(context, session.occurrence, session.followUpAtEpochMillis)
            return
        }
        val occurrence = Occurrence(key.prayer, key.scheduledAtEpochMillis, Strictness.LIGHT)
        PendingTriggers.queue.remove(key)
        AlarmScheduler.cancelFollowUp(context, occurrence)
        AlarmStorage.updateStarted(context, nowEpochMillis) { current -> current.filter { it.key != key } }
        step.outcome?.let { outcome ->
            AlarmStorage.updateFinished(context) {
                it + FinishedRecord(key.prayer, key.scheduledAtEpochMillis, outcome, nowEpochMillis)
            }
            MergedAlarms.finishWithLead(context, key, outcome, nowEpochMillis)
        }
    }
}
