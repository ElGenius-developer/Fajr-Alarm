package com.elgenius.fajralarm.fajr_alarm

data class SyncPlan(
    val toAdd: List<Occurrence>,
    val toKeep: List<Occurrence>,
    val toRemove: List<Occurrence>,
)

object AlarmSyncPlanner {
    /**
     * Diffs the list Dart wants against the real, not-yet-started occurrences already registered.
     * Entries that already started are never removed, never re-added and never counted as kept.
     * A registered entry whose time has come is never removed: it may be due but not delivered yet.
     */
    fun plan(
        desired: List<Occurrence>,
        registered: List<Occurrence>,
        nowEpochMillis: Long,
        started: Set<OccurrenceKey> = emptySet(),
    ): SyncPlan {
        val desiredByKey = desired
            .filter { !it.isDryRun && it.key !in started }
            .associateBy { it.key }
        val registeredByKey = registered
            .filter { !it.isDryRun && it.key !in started }
            .associateBy { it.key }

        val toAdd = mutableListOf<Occurrence>()
        val toKeep = mutableListOf<Occurrence>()
        for (wanted in desiredByKey.values.sortedBy { it.scheduledAtEpochMillis }) {
            val existing = registeredByKey[wanted.key]
            val isFuture = wanted.scheduledAtEpochMillis > nowEpochMillis
            when {
                existing == null && isFuture -> toAdd += wanted
                existing == null -> Unit
                existing.strictness == wanted.strictness || !isFuture -> toKeep += existing
                else -> toAdd += wanted
            }
        }
        val toRemove = registeredByKey.values
            .filter { it.key !in desiredByKey && it.scheduledAtEpochMillis > nowEpochMillis }
            .sortedBy { it.scheduledAtEpochMillis }
        return SyncPlan(toAdd, toKeep, toRemove)
    }
}
