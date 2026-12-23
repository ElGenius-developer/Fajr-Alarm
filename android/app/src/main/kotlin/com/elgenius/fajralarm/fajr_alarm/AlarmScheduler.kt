package com.elgenius.fajralarm.fajr_alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log

data class SyncOutcome(val requested: Int, val scheduled: Int, val kept: Int, val removed: Int)

class SyncFailedException(val scheduledCount: Int, cause: Throwable) : Exception(cause.message, cause)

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
            val registered = AlarmStorage.scheduled(context).filter { !it.isDryRun }
            val startedKeys = AlarmStorage.started(context).map { it.key }.toSet()
            val plan = AlarmSyncPlanner.plan(desired, registered, nowEpochMillis, startedKeys)

            val added = mutableListOf<Occurrence>()
            try {
                plan.toAdd.forEach {
                    registerTrigger(context, it, it.scheduledAtEpochMillis)
                    added += it
                }
            } catch (error: Exception) {
                storeAdded(context, added)
                throw SyncFailedException(added.size, error)
            }
            storeAdded(context, added)

            plan.toRemove.forEach { cancelTrigger(context, it) }
            val removedKeys = plan.toRemove.map { it.key }.toSet()
            AlarmStorage.updateScheduled(context) { current -> current.filter { it.key !in removedKeys } }
            SyncOutcome(desired.size, plan.toAdd.size, plan.toKeep.size, plan.toRemove.size)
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
            val snoozes = AlarmStorage.snoozes(context).filter { it.prayer == prayer && it.isDryRun == isDryRun }
            snoozes.forEach { cancelSnooze(context, it) }
            AlarmStorage.updateSnoozes(context) { current -> current.filter { it !in snoozes } }

            AlarmStorage.updateStarted(context, nowEpochMillis) { current ->
                current.filter { !(it.prayer == prayer && it.isDryRun == isDryRun) }
            }
            if (scheduledAtEpochMillis != null) {
                val key = OccurrenceKey(prayer, scheduledAtEpochMillis, isDryRun)
                AlarmStorage.scheduled(context).filter { it.key == key }.forEach { cancelTrigger(context, it) }
                AlarmStorage.updateScheduled(context) { current -> current.filter { it.key != key } }
            }
        }
    }

    fun cancelAll(context: Context) {
        synchronized(AlarmStorage.lock) {
            AlarmStorage.scheduled(context).forEach { cancelTrigger(context, it) }
            AlarmStorage.snoozes(context).forEach { cancelSnooze(context, it) }
            cancelLegacyPendingIntents(context)
            AlarmStorage.clearAll(context)
            PendingTriggers.queue.clear()
        }
    }

    /** Idempotent: re-registering a stored occurrence reuses its PendingIntent identity. */
    fun restoreAll(context: Context, fromBoot: Boolean, nowEpochMillis: Long) {
        synchronized(AlarmStorage.lock) {
            migrateLegacy(context, fromBoot, nowEpochMillis)

            val decision = BootRestorePolicy.decide(AlarmStorage.scheduled(context), nowEpochMillis)
            decision.register.forEach { registration ->
                guarded("restore ${registration.occurrence.key}") {
                    registerTrigger(context, registration.occurrence, registration.triggerAtEpochMillis)
                }
            }
            val dropped = decision.drop.map { it.key }.toSet()
            decision.drop.forEach { cancelTrigger(context, it) }
            AlarmStorage.updateScheduled(context) { current -> current.filter { it.key !in dropped } }

            restoreSnoozes(context, fromBoot, nowEpochMillis)
        }
    }

    private fun restoreSnoozes(context: Context, fromBoot: Boolean, nowEpochMillis: Long) {
        val all = AlarmStorage.snoozes(context)
        val active = all.filter { it.isSessionActive(nowEpochMillis) }
        AlarmStorage.updateSnoozes(context) { active }
        for (snooze in active) {
            val overdue = snooze.dueAtEpochMillis <= nowEpochMillis
            if (overdue && !fromBoot) continue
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
            val future = at > nowEpochMillis
            if (future || legacyAlarmPending || fromBoot) {
                AlarmStorage.updateScheduled(context) { current ->
                    if (current.any { it.key == occurrence.key }) current else current + occurrence
                }
            }
            if (future) {
                registerTrigger(context, occurrence, at)
            } else if (legacyAlarmPending) {
                registerTrigger(context, occurrence, nowEpochMillis + BootRestorePolicy.OVERDUE_RING_DELAY_MS)
            }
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

    private fun storeAdded(context: Context, added: List<Occurrence>) {
        if (added.isEmpty()) return
        val addedKeys = added.map { it.key }.toSet()
        AlarmStorage.updateScheduled(context) { current -> current.filter { it.key !in addedKeys } + added }
    }

    private fun registerTrigger(context: Context, occurrence: Occurrence, triggerAtEpochMillis: Long) {
        val uri = OccurrenceIdentity.triggerUri(occurrence.key)
        register(context, uri, occurrence, triggerAtEpochMillis)
    }

    private fun registerSnooze(context: Context, snooze: SnoozeRecord, triggerAtEpochMillis: Long) {
        val occurrence = Occurrence(snooze.prayer, snooze.occurrenceAtEpochMillis, snooze.strictness, snooze.isDryRun)
        register(context, OccurrenceIdentity.snoozeUri(snooze.occurrenceKey), occurrence, triggerAtEpochMillis)
    }

    private fun register(context: Context, uri: String, occurrence: Occurrence, triggerAtEpochMillis: Long) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val triggerPendingIntent = PendingIntent.getBroadcast(
            context,
            OccurrenceIdentity.requestCode(uri),
            triggerIntent(context, uri).putOccurrence(occurrence),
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
