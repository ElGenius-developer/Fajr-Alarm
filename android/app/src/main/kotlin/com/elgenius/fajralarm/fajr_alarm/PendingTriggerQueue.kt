package com.elgenius.fajralarm.fajr_alarm

import android.content.Context

/** The app while it is in front. [onDelivered] runs once Dart has taken the trigger. */
fun interface TriggerReceiver {
    fun receive(payload: TriggerPayload, onDelivered: () -> Unit)
}

/**
 * Triggers waiting for Dart, oldest first, so a second alarm that fires while the first one
 * rings is handed over after the first is finished instead of being lost.
 */
class PendingTriggerQueue {
    private val items = ArrayDeque<TriggerPayload>()

    /** Set only while the activity is resumed, on the main thread. */
    var appInFront: TriggerReceiver? = null

    /** Queues the trigger of an alarm that just rang and pushes a real one to the app in front. */
    fun offer(payload: TriggerPayload) {
        enqueue(payload)
        if (!payload.isDryRun) appInFront?.receive(payload) { remove(payload.key) }
    }

    @Synchronized
    fun enqueue(payload: TriggerPayload): Boolean {
        val index = items.indexOfFirst { it.key == payload.key }
        if (index >= 0) {
            items[index] = payload
            return false
        }
        items.addLast(payload)
        return true
    }

    @Synchronized
    fun remove(key: OccurrenceKey) {
        items.removeAll { it.key == key }
    }

    @Synchronized
    fun removeEnded(prayer: String, isDryRun: Boolean) {
        items.removeAll { it.prayer == prayer && it.isDryRun == isDryRun }
    }

    @Synchronized
    fun poll(): TriggerPayload? = items.removeFirstOrNull()

    @Synchronized
    fun clear() = items.clear()

    @Synchronized
    fun size(): Int = items.size
}

object PendingTriggers {
    val queue = PendingTriggerQueue()

    fun payload(context: Context, occurrence: Occurrence, nowEpochMillis: Long) = TriggerPayload(
        isDryRun = occurrence.isDryRun,
        snoozeUsed = AlarmStorage.isSnoozeUsed(
            context,
            nowEpochMillis,
            occurrence.prayer,
            occurrence.scheduledAtEpochMillis,
            occurrence.isDryRun,
        ),
        prayer = occurrence.prayer,
        scheduledAtEpochMillis = occurrence.scheduledAtEpochMillis,
        strictness = occurrence.strictness,
    )
}
