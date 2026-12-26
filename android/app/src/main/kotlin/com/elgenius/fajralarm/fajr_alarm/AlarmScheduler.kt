package com.elgenius.fajralarm.fajr_alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log

/** Every mutation runs under [AlarmStorage.lock], so overlapping calls cannot interleave. */
object AlarmScheduler {
    private const val TAG = "AlarmScheduler"
    private const val REQUEST_CODE_LEGACY_ALARM = 1001
    private const val REQUEST_CODE_SHOW = 1002
    private const val REQUEST_CODE_LEGACY_SNOOZE = 1003
    private const val PENDING_FLAGS = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    private const val LOOKUP_FLAGS = PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE

    fun syncAlarms(context: Context, desired: List<Occurrence>, nowEpochMillis: Long): SyncOutcome =
        synchronized(AlarmStorage.lock) {
            migrateLegacy(context, fromBoot = false, nowEpochMillis = nowEpochMillis)
            val registrar = object : TriggerRegistrar {
                override fun register(occurrence: Occurrence) =
                    registerTrigger(context, occurrence, occurrence.scheduledAtEpochMillis)

                override fun cancel(occurrence: Occurrence) = cancelTrigger(context, occurrence)
            }
            val outcome = AlarmSyncExecutor.run(
                desired = desired,
                stored = AlarmStorage.scheduled(context),
                started = (AlarmStorage.started(context) + AlarmStorage.merges(context).map { it.member })
                    .map { it.key }
                    .toSet(),
                nowEpochMillis = nowEpochMillis,
                registrar = registrar,
            ) { updated -> AlarmStorage.updateScheduled(context) { updated } }
            AlarmStorage.snoozes(context)
                .filter { it.isSessionActive(nowEpochMillis) && it.dueAtEpochMillis > nowEpochMillis }
                .forEach { snooze ->
                    guarded("restore snooze ${snooze.occurrenceKey}") {
                        registerSnooze(context, snooze, snooze.dueAtEpochMillis)
                    }
                }
            RingSessions.rearm(context, nowEpochMillis)
            outcome
        }

    fun scheduleDryRun(context: Context, scheduledAtEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            val dryRun = Occurrence(AlarmDefaults.PRAYER, scheduledAtEpochMillis, AlarmDefaults.STRICTNESS, true)
            registerTrigger(context, dryRun, scheduledAtEpochMillis)
            val previous = AlarmStorage.scheduled(context).filter { it.isDryRun && it.key != dryRun.key }
            previous.forEach { cancelTrigger(context, it) }
            AlarmStorage.updateScheduled(context) { current -> current.filter { !it.isDryRun } + dryRun }
        }
    }

    fun cancelDryRun(context: Context) {
        synchronized(AlarmStorage.lock) {
            AlarmStorage.scheduled(context).filter { it.isDryRun }.forEach { cancelTrigger(context, it) }
            AlarmStorage.updateScheduled(context) { current -> current.filter { !it.isDryRun } }
        }
    }

    fun scheduleSnooze(context: Context, snooze: SnoozeRecord, nowEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            registerSnooze(context, snooze, snooze.dueAtEpochMillis)
            AlarmStorage.updateSnoozes(context) { SnoozePolicy.upsert(it, snooze, nowEpochMillis) }
        }
    }

    /**
     * Records that an occurrence rang: it leaves the scheduled list so a reboot never restores it
     * again. Receivers call it before starting the service.
     */
    fun markStarted(context: Context, occurrence: Occurrence, nowEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            RingSessions.sweepUnanswered(context, nowEpochMillis)
            AlarmStorage.updateScheduled(context) { current -> current.filter { it.key != occurrence.key } }
            AlarmStorage.updateStarted(context, nowEpochMillis) { current ->
                current.filter { it.key != occurrence.key } + occurrence
            }
        }
    }

    /** Ends the started occurrence(s) of one prayer, its snooze and its stored entry; nothing else. */
    fun endActive(
        context: Context,
        prayer: String,
        scheduledAtEpochMillis: Long?,
        isDryRun: Boolean,
        nowEpochMillis: Long,
    ) {
        synchronized(AlarmStorage.lock) {
            dropSnoozes(context) { it.prayer == prayer && it.isDryRun == isDryRun }

            AlarmStorage.updateStarted(context, nowEpochMillis) { current ->
                current.filter { !(it.prayer == prayer && it.isDryRun == isDryRun) }
            }
            PendingTriggers.queue.removeEnded(prayer, isDryRun)
            if (!isDryRun) {
                RingSessions.end(context, prayer)
                AlarmStorage.updateMerges(context) { MergePolicy.end(it, prayer) }
            }
            if (scheduledAtEpochMillis != null) {
                val key = OccurrenceKey(prayer, scheduledAtEpochMillis, isDryRun)
                AlarmStorage.scheduled(context).filter { it.key == key }.forEach { cancelTrigger(context, it) }
                AlarmStorage.updateScheduled(context) { current -> current.filter { it.key != key } }
            }
        }
    }

    /** A merged member rings only through its lead: everything armed for it goes. */
    fun cancelRings(context: Context, occurrence: Occurrence, nowEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            val key = occurrence.key
            cancelFollowUp(context, occurrence)
            AlarmStorage.updateSessions(context) { current -> current.filter { it.key != key } }
            dropSnoozes(context) { it.occurrenceKey == key }
            AlarmStorage.updateStarted(context, nowEpochMillis) { current -> current.filter { it.key != key } }
            cancelTrigger(context, occurrence)
            AlarmStorage.updateScheduled(context) { current -> current.filter { it.key != key } }
            PendingTriggers.queue.remove(key)
        }
    }

    /** Cancels a snooze still ahead of a lead that rings now; the one snooze stays used. */
    fun spendSnooze(context: Context, key: OccurrenceKey, nowEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            val pending = AlarmStorage.snoozes(context)
                .filter { it.occurrenceKey == key && it.dueAtEpochMillis > nowEpochMillis }
            pending.forEach { cancelSnooze(context, it) }
            AlarmStorage.updateSnoozes(context) { current ->
                current.map { if (it in pending) it.copy(dueAtEpochMillis = nowEpochMillis) else it }
            }
        }
    }

    private fun dropSnoozes(context: Context, matches: (SnoozeRecord) -> Boolean) {
        val dropped = AlarmStorage.snoozes(context).filter(matches)
        dropped.forEach { cancelSnooze(context, it) }
        AlarmStorage.updateSnoozes(context) { current -> current.filter { it !in dropped } }
    }

    fun cancelAll(context: Context) {
        synchronized(AlarmStorage.lock) {
            AlarmStorage.scheduled(context).forEach { cancelTrigger(context, it) }
            AlarmStorage.snoozes(context).forEach { cancelSnooze(context, it) }
            cancelLegacyPendingIntents(context)
            RingSessions.clearAll(context)
            AlarmStorage.clearAll(context)
            PendingTriggers.queue.clear()
        }
    }

    /** Idempotent: re-registering a stored occurrence reuses its PendingIntent identity. */
    fun restoreAll(context: Context, fromBoot: Boolean, nowEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            migrateLegacy(context, fromBoot, nowEpochMillis)
            val sounding = AlarmForegroundService.currentOccurrence().key
                .takeIf { AlarmForegroundService.isRinging }

            val merges = AlarmStorage.merges(context)
            val ringing = if (fromBoot) {
                BootRestorePolicy.resumable(
                    AlarmStorage.started(context),
                    AlarmStorage.snoozes(context),
                    nowEpochMillis,
                    sounding,
                    merges.map { it.member.key }.toSet(),
                )
            } else {
                emptyList()
            }
            val decision = BootRestorePolicy.decide(AlarmStorage.scheduled(context), nowEpochMillis, ringing) {
                MergePolicy.latestAt(merges, it)
            }
            decision.register.forEach { registration ->
                guarded("restore ${registration.occurrence.key}") {
                    registerTrigger(context, registration.occurrence, registration.triggerAtEpochMillis)
                }
            }
            val dropped = decision.drop.map { it.key }.toSet()
            decision.drop.forEach { cancelTrigger(context, it) }
            AlarmStorage.updateScheduled(context) { current -> current.filter { it.key !in dropped } }

            restoreSnoozes(context, fromBoot, nowEpochMillis, sounding)
            if (fromBoot) {
                guarded("restore ring sessions") { RingSessions.restoreAfterBoot(context, nowEpochMillis, sounding) }
            } else {
                guarded("rearm ring sessions") { RingSessions.rearm(context, nowEpochMillis) }
            }
        }
    }

    private fun restoreSnoozes(
        context: Context,
        fromBoot: Boolean,
        nowEpochMillis: Long,
        sounding: OccurrenceKey?,
    ) {
        val all = AlarmStorage.snoozes(context)
        val active = all.filter { it.isSessionActive(nowEpochMillis) }
        AlarmStorage.updateSnoozes(context) { active }
        for (snooze in active) {
            val overdue = snooze.dueAtEpochMillis <= nowEpochMillis
            if (overdue && (!fromBoot || snooze.occurrenceKey == sounding)) continue
            val triggerAt = if (overdue) nowEpochMillis + BootRestorePolicy.OVERDUE_RING_DELAY_MS else snooze.dueAtEpochMillis
            guarded("restore snooze ${snooze.occurrenceKey}") { registerSnooze(context, snooze, triggerAt) }
        }
    }

    /**
     * Moves the v1.0 single alarm to the new identity: register the new alarm first, then cancel
     * request code 1001, then drop the old keys, so there is neither a double ring nor a gap.
     */
    private fun migrateLegacy(context: Context, fromBoot: Boolean, nowEpochMillis: Long) {
        val legacy = AlarmStorage.legacy(context) ?: return
        val migrated = LegacyMigration.migrate(legacy)
        val legacyAlarmPending = legacyPendingIntentExists(context, REQUEST_CODE_LEGACY_ALARM)
        val legacySnoozePending = legacyPendingIntentExists(context, REQUEST_CODE_LEGACY_SNOOZE)

        migrated.scheduled?.let { occurrence ->
            val at = occurrence.scheduledAtEpochMillis
            val triggerAt = LegacyMigration.triggerAt(at, nowEpochMillis, legacyAlarmPending)
            val recent = nowEpochMillis - at < BootRestorePolicy.STALE_GRACE_MS
            if (triggerAt != null || (fromBoot && recent)) {
                AlarmStorage.updateScheduled(context) { current ->
                    if (current.any { it.key == occurrence.key }) current else current + occurrence
                }
            }
            triggerAt?.let { registerTrigger(context, occurrence, it) }
        }
        migrated.snooze?.takeIf { it.isSessionActive(nowEpochMillis) }?.let { snooze ->
            AlarmStorage.updateSnoozes(context) { SnoozePolicy.upsert(it, snooze, nowEpochMillis) }
            if (snooze.dueAtEpochMillis > nowEpochMillis) {
                registerSnooze(context, snooze, snooze.dueAtEpochMillis)
            } else if (legacySnoozePending) {
                registerSnooze(context, snooze, nowEpochMillis + BootRestorePolicy.OVERDUE_RING_DELAY_MS)
            }
        }

        cancelLegacyPendingIntents(context)
        AlarmStorage.clearLegacy(context)
    }

    private fun registerTrigger(context: Context, occurrence: Occurrence, triggerAtEpochMillis: Long) {
        val uri = OccurrenceIdentity.triggerUri(occurrence.key)
        register(context, uri, occurrence, triggerAtEpochMillis)
    }

    fun registerFollowUp(context: Context, occurrence: Occurrence, triggerAtEpochMillis: Long) {
        register(context, OccurrenceIdentity.followUpUri(occurrence.key), occurrence, triggerAtEpochMillis) {
            putExtra(AlarmExtras.FOLLOW_UP, true)
        }
    }

    fun cancelFollowUp(context: Context, occurrence: Occurrence) =
        cancelByUri(context, OccurrenceIdentity.followUpUri(occurrence.key))

    private fun registerSnooze(context: Context, snooze: SnoozeRecord, triggerAtEpochMillis: Long) {
        val occurrence = Occurrence(snooze.prayer, snooze.occurrenceAtEpochMillis, snooze.strictness, snooze.isDryRun)
        register(context, OccurrenceIdentity.snoozeUri(snooze.occurrenceKey), occurrence, triggerAtEpochMillis)
    }

    private fun register(
        context: Context,
        uri: String,
        occurrence: Occurrence,
        triggerAtEpochMillis: Long,
        configure: Intent.() -> Unit = {},
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val triggerPendingIntent = PendingIntent.getBroadcast(
            context,
            OccurrenceIdentity.requestCode(uri),
            triggerIntent(context, uri).putOccurrence(occurrence).apply(configure),
            PENDING_FLAGS,
        )
        val showPendingIntent = PendingIntent.getActivity(
            context,
            REQUEST_CODE_SHOW,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            },
            PENDING_FLAGS,
        )
        alarmManager.setAlarmClock(
            AlarmManager.AlarmClockInfo(triggerAtEpochMillis, showPendingIntent),
            triggerPendingIntent,
        )
    }

    private fun cancelTrigger(context: Context, occurrence: Occurrence) =
        cancelByUri(context, OccurrenceIdentity.triggerUri(occurrence.key))

    private fun cancelSnooze(context: Context, snooze: SnoozeRecord) =
        cancelByUri(context, OccurrenceIdentity.snoozeUri(snooze.occurrenceKey))

    private fun cancelByUri(context: Context, uri: String) {
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            OccurrenceIdentity.requestCode(uri),
            triggerIntent(context, uri),
            LOOKUP_FLAGS,
        ) ?: return
        cancel(context, pendingIntent)
    }

    private fun cancelLegacyPendingIntents(context: Context) {
        for (requestCode in intArrayOf(REQUEST_CODE_LEGACY_ALARM, REQUEST_CODE_LEGACY_SNOOZE)) {
            legacyPendingIntent(context, requestCode)?.let { cancel(context, it) }
        }
    }

    private fun cancel(context: Context, pendingIntent: PendingIntent) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    private fun legacyPendingIntentExists(context: Context, requestCode: Int) =
        legacyPendingIntent(context, requestCode) != null

    private fun legacyPendingIntent(context: Context, requestCode: Int): PendingIntent? =
        PendingIntent.getBroadcast(context, requestCode, Intent(context, AlarmReceiver::class.java), LOOKUP_FLAGS)

    private fun triggerIntent(context: Context, uri: String) =
        Intent(context, AlarmReceiver::class.java).apply { data = Uri.parse(uri) }

    private inline fun guarded(what: String, block: () -> Unit) {
        try {
            block()
        } catch (error: SecurityException) {
            Log.e(TAG, "Could not $what", error)
        }
    }
}
