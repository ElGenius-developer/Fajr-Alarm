package com.elgenius.fajralarm.fajr_alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.core.content.ContextCompat

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val now = System.currentTimeMillis()
        val occurrence = intent.toOccurrence(now)
        when (intent.action) {
            ACTION_STOP_RING -> command(context, occurrence, now) { RingSessionPolicy.stop(it) }
            ACTION_SNOOZE -> command(context, occurrence, now) { RingSessionPolicy.snooze(it, now) }
            else -> ring(context, occurrence, intent.getBooleanExtra(AlarmExtras.FOLLOW_UP, false), now)
        }
    }

    private fun command(context: Context, occurrence: Occurrence, now: Long, step: (RingSession) -> SessionStep) {
        RingSessions.apply(context, occurrence.prayer, occurrence.scheduledAtEpochMillis, now, step)
        // An answered ring must not be offered to the app again.
        PendingTriggers.queue.remove(occurrence.key)
        AlarmForegroundService.silence(context, occurrence)
    }

    private fun ring(context: Context, occurrence: Occurrence, isFollowUp: Boolean, now: Long) {
        try {
            if (!isFollowUp) AlarmScheduler.markStarted(context, occurrence, now)
            val isSession = !occurrence.isDryRun && !Strictness.isStrict(occurrence.strictness)
            if (isSession && !RingSessions.onAlarm(context, occurrence, isFollowUp, now)) {
                AlarmForegroundService.silence(context, occurrence)
                return
            }
        } catch (error: RuntimeException) {
            // The alarm must still ring if its bookkeeping fails.
            Log.e("AlarmReceiver", "Could not record the started alarm", error)
        }
        val serviceIntent = Intent(context, AlarmForegroundService::class.java).apply {
            action = AlarmForegroundService.ACTION_START
            putOccurrence(occurrence)
        }
        ContextCompat.startForegroundService(context, serviceIntent)
    }

    companion object {
        const val ACTION_STOP_RING = "com.elgenius.fajralarm.action.STOP_RING"
        const val ACTION_SNOOZE = "com.elgenius.fajralarm.action.SNOOZE"
    }
}
