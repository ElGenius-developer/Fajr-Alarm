package com.elgenius.fajralarm.fajr_alarm

/**
 * Triggers waiting for Dart, oldest first, so a second alarm that fires while the first one
 * rings is handed over after the first is finished instead of being lost.
 */
class PendingTriggerQueue {
    private val items = ArrayDeque<TriggerPayload>()

    @Synchronized
    fun enqueue(payload: TriggerPayload): Boolean {
        if (items.any { it.key == payload.key }) return false
        items.addLast(payload)
        return true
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
}
