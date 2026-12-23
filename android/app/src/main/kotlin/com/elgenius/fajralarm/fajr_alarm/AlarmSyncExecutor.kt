package com.elgenius.fajralarm.fajr_alarm

interface TriggerRegistrar {
    fun register(occurrence: Occurrence)

    fun cancel(occurrence: Occurrence)
}

data class SyncOutcome(val requested: Int, val scheduled: Int, val kept: Int, val removed: Int)

class SyncFailedException(val scheduledCount: Int, cause: Throwable) : Exception(cause.message, cause)

object AlarmSyncExecutor {
    /**
     * Kept future alarms are registered again: the OS can drop alarms (force-stop, a revoked
     * exact-alarm permission, a failed boot restore) while the stored list still names them, and
     * registering the same PendingIntent twice is harmless. Nothing is removed unless every
     * registration succeeds.
     */
    fun run(
        desired: List<Occurrence>,
        stored: List<Occurrence>,
        started: Set<OccurrenceKey>,
        nowEpochMillis: Long,
        registrar: TriggerRegistrar,
        save: (List<Occurrence>) -> Unit,
    ): SyncOutcome {
        val plan = AlarmSyncPlanner.plan(desired, stored.filter { !it.isDryRun }, nowEpochMillis, started)
        val toRegister = (plan.toAdd + plan.toKeep.filter { it.scheduledAtEpochMillis > nowEpochMillis })
            .sortedBy { it.scheduledAtEpochMillis }

        val added = mutableListOf<Occurrence>()
        try {
            toRegister.forEach {
                registrar.register(it)
                if (it in plan.toAdd) added += it
            }
        } catch (error: Exception) {
            save(merge(stored, added))
            throw SyncFailedException(added.size, error)
        }

        plan.toRemove.forEach(registrar::cancel)
        val removedKeys = plan.toRemove.map { it.key }.toSet()
        save(
            merge(stored, added).filter {
                it.key !in removedKeys &&
                    nowEpochMillis - it.scheduledAtEpochMillis < BootRestorePolicy.STALE_GRACE_MS
            },
        )
        return SyncOutcome(desired.size, added.size, plan.toKeep.size, plan.toRemove.size)
    }

    private fun merge(stored: List<Occurrence>, added: List<Occurrence>): List<Occurrence> {
        val addedKeys = added.map { it.key }.toSet()
        return stored.filter { it.key !in addedKeys } + added
    }
}
