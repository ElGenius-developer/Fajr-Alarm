package com.elgenius.fajralarm.fajr_alarm

import android.content.Context
import android.content.SharedPreferences

/**
 * Direct-Boot-safe storage backed by Android `deviceProtectedStorage` so scheduled
 * alarm metadata survives device reboots before the user unlocks the lock screen.
 *
 * Scheduled, snoozed and started occurrences are JSON arrays. Every read-modify-write
 * runs under [lock], which the scheduler shares to serialize its own operations.
 */
object AlarmStorage {
    val lock = Any()

    private const val PREFS_NAME = "fajr_alarm_direct_boot_prefs"
    private const val KEY_SCHEDULED = "scheduled_occurrences_v2"
    private const val KEY_SNOOZES = "snoozes_v2"
    private const val KEY_STARTED = "started_occurrences_v2"
    private const val KEY_SESSIONS = "ring_sessions_v1"
    private const val KEY_FINISHED = "finished_occurrences_v1"
    private const val KEY_MERGES = "merged_alarms_v1"

    private const val LEGACY_SCHEDULED_AT = "scheduled_at_epoch_millis"
    private const val LEGACY_IS_DRY_RUN = "is_dry_run"
    private const val LEGACY_SNOOZED_AT = "snoozed_at_epoch_millis"
    private const val LEGACY_SNOOZE_DUE_AT = "snooze_due_at_epoch_millis"
    private const val LEGACY_SNOOZE_IS_DRY_RUN = "snooze_is_dry_run"

    /** Started records are only needed while a prayer rings; older ones are leftovers. */
    private const val STARTED_RETENTION_MS = 24 * 60 * 60 * 1_000L

    private fun prefs(context: Context): SharedPreferences {
        val deviceContext = context.createDeviceProtectedStorageContext()
        return deviceContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    }

    fun scheduled(context: Context): List<Occurrence> = synchronized(lock) {
        AlarmStateCodec.decodeOccurrences(prefs(context).getString(KEY_SCHEDULED, null))
    }

    fun updateScheduled(context: Context, transform: (List<Occurrence>) -> List<Occurrence>) {
        synchronized(lock) {
            val updated = transform(scheduled(context))
            prefs(context).edit().putString(KEY_SCHEDULED, AlarmStateCodec.encodeOccurrences(updated)).apply()
        }
    }

    fun snoozes(context: Context): List<SnoozeRecord> = synchronized(lock) {
        AlarmStateCodec.decodeSnoozes(prefs(context).getString(KEY_SNOOZES, null))
    }

    fun updateSnoozes(context: Context, transform: (List<SnoozeRecord>) -> List<SnoozeRecord>) {
        synchronized(lock) {
            val updated = transform(snoozes(context))
            prefs(context).edit().putString(KEY_SNOOZES, AlarmStateCodec.encodeSnoozes(updated)).apply()
        }
    }

    fun started(context: Context): List<Occurrence> = synchronized(lock) {
        AlarmStateCodec.decodeOccurrences(prefs(context).getString(KEY_STARTED, null))
    }

    fun updateStarted(context: Context, nowEpochMillis: Long, transform: (List<Occurrence>) -> List<Occurrence>) {
        synchronized(lock) {
            val updated = transform(started(context))
                .filter { nowEpochMillis - it.scheduledAtEpochMillis < STARTED_RETENTION_MS }
            prefs(context).edit().putString(KEY_STARTED, AlarmStateCodec.encodeOccurrences(updated)).apply()
        }
    }

    fun sessions(context: Context): List<RingSession> = synchronized(lock) {
        AlarmStateCodec.decodeSessions(prefs(context).getString(KEY_SESSIONS, null))
    }

    fun updateSessions(context: Context, transform: (List<RingSession>) -> List<RingSession>) {
        synchronized(lock) {
            val updated = transform(sessions(context))
            prefs(context).edit().putString(KEY_SESSIONS, AlarmStateCodec.encodeSessions(updated)).apply()
        }
    }

    fun finished(context: Context): List<FinishedRecord> = synchronized(lock) {
        AlarmStateCodec.decodeFinished(prefs(context).getString(KEY_FINISHED, null))
    }

    fun updateFinished(context: Context, transform: (List<FinishedRecord>) -> List<FinishedRecord>) {
        synchronized(lock) {
            val updated = transform(finished(context))
            prefs(context).edit().putString(KEY_FINISHED, AlarmStateCodec.encodeFinished(updated)).apply()
        }
    }

    fun merges(context: Context): List<MergeEntry> = synchronized(lock) {
        AlarmStateCodec.decodeMerges(prefs(context).getString(KEY_MERGES, null))
    }

    fun updateMerges(context: Context, transform: (List<MergeEntry>) -> List<MergeEntry>) {
        synchronized(lock) {
            val updated = transform(merges(context))
            prefs(context).edit().putString(KEY_MERGES, AlarmStateCodec.encodeMerges(updated)).apply()
        }
    }

    fun isSnoozeUsed(
        context: Context,
        nowEpochMillis: Long,
        prayer: String,
        occurrenceAtEpochMillis: Long,
        isDryRun: Boolean,
    ): Boolean = SnoozePolicy.isUsed(snoozes(context), nowEpochMillis, prayer, occurrenceAtEpochMillis, isDryRun)

    fun hasScheduledAlarms(context: Context): Boolean = synchronized(lock) {
        scheduled(context).isNotEmpty() || legacy(context)?.scheduledAtEpochMillis != null
    }

    fun legacy(context: Context): LegacyAlarmState? = synchronized(lock) {
        val sp = prefs(context)
        val scheduledAt = sp.getLong(LEGACY_SCHEDULED_AT, -1L).takeIf { it > 0L }
        val snoozedAt = sp.getLong(LEGACY_SNOOZED_AT, -1L).takeIf { it > 0L }
        if (scheduledAt == null && snoozedAt == null) return null
        LegacyAlarmState(
            scheduledAtEpochMillis = scheduledAt,
            isDryRun = sp.getBoolean(LEGACY_IS_DRY_RUN, false),
            snoozedAtEpochMillis = snoozedAt,
            snoozeDueAtEpochMillis = sp.getLong(LEGACY_SNOOZE_DUE_AT, -1L).takeIf { it > 0L },
            snoozeIsDryRun = sp.getBoolean(LEGACY_SNOOZE_IS_DRY_RUN, false),
        )
    }

    fun clearLegacy(context: Context) {
        synchronized(lock) {
            prefs(context).edit()
                .remove(LEGACY_SCHEDULED_AT)
                .remove(LEGACY_IS_DRY_RUN)
                .remove(LEGACY_SNOOZED_AT)
                .remove(LEGACY_SNOOZE_DUE_AT)
                .remove(LEGACY_SNOOZE_IS_DRY_RUN)
                .apply()
        }
    }

    fun clearAll(context: Context) {
        synchronized(lock) {
            prefs(context).edit()
                .remove(KEY_SCHEDULED)
                .remove(KEY_SNOOZES)
                .remove(KEY_STARTED)
                .remove(KEY_SESSIONS)
                .remove(KEY_FINISHED)
                .remove(KEY_MERGES)
                .apply()
            clearLegacy(context)
        }
    }
}
