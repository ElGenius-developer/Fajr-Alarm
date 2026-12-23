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
        try {
            AlarmScheduler.markStarted(context, occurrence, now)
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
}
