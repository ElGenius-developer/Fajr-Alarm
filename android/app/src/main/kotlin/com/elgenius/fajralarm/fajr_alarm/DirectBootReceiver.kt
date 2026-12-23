package com.elgenius.fajralarm.fajr_alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Restores the exact alarm schedule after a device reboot, including before lock-screen
 * unlock via `LOCKED_BOOT_COMPLETED` and `deviceProtectedStorage`, and after an app update.
 * It only re-registers with AlarmManager and never starts the foreground service from boot.
 */
class DirectBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val fromBoot = when (intent.action) {
            Intent.ACTION_LOCKED_BOOT_COMPLETED, Intent.ACTION_BOOT_COMPLETED -> true
            Intent.ACTION_MY_PACKAGE_REPLACED -> false
            else -> return
        }
        AlarmScheduler.restoreAll(context, fromBoot, System.currentTimeMillis())
    }
}
