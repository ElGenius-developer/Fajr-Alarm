package com.elgenius.fajralarm.fajr_alarm

import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Handles MethodChannel calls for `com.elgenius.fajralarm/alarm_platform`.
 */
class AlarmPlatformPlugin(
    private val activity: Activity,
    private val consumePendingTrigger: () -> Map<String, Any>?,
) : MethodChannel.MethodCallHandler {

    private val appContext: Context
        get() = activity.applicationContext

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "syncAlarms" -> handleSyncAlarms(call, result)
            "scheduleDryRunAlarm" -> handleScheduleDryRun(call, result)
            "cancelDryRunAlarm" -> {
                AlarmScheduler.cancelDryRun(appContext)
                result.success(null)
            }
            "scheduleSnoozeAlarm" -> handleScheduleSnoozeAlarm(call, result)
            "endActiveAlarm" -> handleEndActiveAlarm(call, result)
            "cancelAllAlarms" -> {
                AlarmScheduler.cancelAll(appContext)
                stopAlarmService()
                result.success(null)
            }
            "startRinging" -> handleStartRinging(call, result)
            "absorbAlarm" -> handleAbsorb(call, result)
            "snoozeAlarm" -> handleSessionCommand(call, result, RingSessionPolicy::snooze)
            "stopRing" -> handleSessionCommand(call, result) { session, _ -> RingSessionPolicy.stop(session) }
            "holdForChallenge" -> handleSessionCommand(call, result, RingSessionPolicy::hold)
            "leaveChallenge" -> handleSessionCommand(call, result, RingSessionPolicy::leave)
            "getActiveAlarm" -> result.success(activeAlarm(call.argument<String>("prayer")))
            "getActiveAlarms" -> result.success(activeAlarms())
            "takeFinishedAlarms" -> result.success(
                RingSessions.takeFinished(appContext, System.currentTimeMillis()).map {
                    mapOf(
                        "prayer" to it.prayer,
                        "scheduledAtEpochMillis" to it.scheduledAtEpochMillis,
                        "outcome" to it.outcome,
                        "atEpochMillis" to it.atEpochMillis,
                    )
                },
            )
            "stopRinging" -> {
                if (appMayStopRinging()) stopAlarmService()
                result.success(null)
            }
            "muteRingingAudio" -> {
                sendServiceAction(AlarmForegroundService.ACTION_MUTE)
                result.success(null)
            }
            "unmuteRingingAudio" -> {
                sendServiceAction(AlarmForegroundService.ACTION_UNMUTE)
                result.success(null)
            }
            "enableScreenPinning" -> {
                try {
                    activity.startLockTask()
                } catch (_: IllegalStateException) {
                } catch (_: SecurityException) {
                }
                result.success(null)
            }
            "disableScreenPinning" -> {
                try {
                    activity.stopLockTask()
                } catch (_: IllegalStateException) {
                } catch (_: SecurityException) {
                }
                result.success(null)
            }
            "canUseFullScreenIntent" -> {
                result.success(canUseFullScreenIntent())
            }
            "requestFullScreenIntentPermission" -> {
                requestFullScreenIntentPermission()
                result.success(null)
            }
            "isIgnoringBatteryOptimizations" -> {
                result.success(isIgnoringBatteryOptimizations())
            }
            "requestIgnoreBatteryOptimizations" -> {
                requestIgnoreBatteryOptimizations()
                result.success(null)
            }
            "consumePendingAlarmTrigger" -> {
                result.success(consumePendingTrigger())
            }
            else -> result.notImplemented()
        }
    }

    private fun handleSyncAlarms(call: MethodCall, result: MethodChannel.Result) {
        val entries = call.argument<List<Map<String, Any?>>>("alarms")
        val desired = entries?.map { parseOccurrence(it) }
        if (desired == null || desired.any { it == null }) {
            result.error("INVALID_ARGS", "alarms must be a list of {prayer, scheduledAtEpochMillis, strictness}", null)
            return
        }
        try {
            val outcome = AlarmScheduler.syncAlarms(appContext, desired.filterNotNull(), System.currentTimeMillis())
            result.success(
                mapOf(
                    "requested" to outcome.requested,
                    "scheduled" to outcome.scheduled,
                    "kept" to outcome.kept,
                    "removed" to outcome.removed,
                ),
            )
        } catch (failure: SyncFailedException) {
            val details = mapOf("scheduledCount" to failure.scheduledCount, "requestedCount" to desired.size)
            val code = if (failure.cause is SecurityException) "PERMISSION_DENIED" else "SCHEDULE_FAILED"
            result.error(code, failure.message, details)
        }
    }

    private fun parseOccurrence(entry: Map<String, Any?>): Occurrence? {
        val prayer = entry["prayer"] as? String ?: return null
        val scheduledAt = (entry["scheduledAtEpochMillis"] as? Number)?.toLong() ?: return null
        val strictness = entry["strictness"] as? String ?: AlarmDefaults.STRICTNESS
        return Occurrence(prayer, scheduledAt, strictness)
    }

    private fun handleScheduleDryRun(call: MethodCall, result: MethodChannel.Result) {
        val epochMillis = call.argument<Number>("scheduledAtEpochMillis")?.toLong()
        if (epochMillis == null) {
            result.error("INVALID_ARGS", "scheduledAtEpochMillis is required", null)
            return
        }
        try {
            AlarmScheduler.scheduleDryRun(appContext, epochMillis)
            result.success(null)
        } catch (se: SecurityException) {
            result.error("PERMISSION_DENIED", se.message, null)
        }
    }

    private fun handleScheduleSnoozeAlarm(call: MethodCall, result: MethodChannel.Result) {
        val epochMillis = call.argument<Number>("scheduledAtEpochMillis")?.toLong()
        if (epochMillis == null) {
            result.error("INVALID_ARGS", "scheduledAtEpochMillis is required", null)
            return
        }
        val now = System.currentTimeMillis()
        val snooze = SnoozeRecord(
            prayer = call.argument<String>("prayer") ?: AlarmDefaults.PRAYER,
            occurrenceAtEpochMillis = call.argument<Number>("occurrenceAtEpochMillis")?.toLong() ?: epochMillis,
            strictness = call.argument<String>("strictness") ?: AlarmDefaults.STRICTNESS,
            isDryRun = call.argument<Boolean>("isDryRun") ?: false,
            dueAtEpochMillis = epochMillis,
            firstSnoozedAtEpochMillis = now,
        )
        try {
            AlarmScheduler.scheduleSnooze(appContext, snooze, now)
            result.success(null)
        } catch (se: SecurityException) {
            result.error("PERMISSION_DENIED", se.message, null)
        }
    }

    private fun handleEndActiveAlarm(call: MethodCall, result: MethodChannel.Result) {
        val prayer = call.argument<String>("prayer") ?: AlarmDefaults.PRAYER
        val scheduledAt = call.argument<Number>("scheduledAtEpochMillis")?.toLong()
        val isDryRun = call.argument<Boolean>("isDryRun") ?: false
        AlarmScheduler.endActive(appContext, prayer, scheduledAt, isDryRun, System.currentTimeMillis())
        if (AlarmForegroundService.isRinging &&
            AlarmForegroundService.currentPrayer == prayer &&
            AlarmForegroundService.currentIsDryRun == isDryRun
        ) {
            stopAlarmService()
        } else {
            AlarmForegroundService.refresh(appContext)
        }
        result.success(null)
    }

    // While held, the app is ending the challenge in front of the waiting alarm.
    private fun appMayStopRinging(): Boolean = !AlarmForegroundService.isHeld && !(
        AlarmForegroundService.isRinging && MergePolicy.outlivesStop(
            AlarmForegroundService.currentOccurrence(),
            AlarmStorage.merges(appContext),
            AlarmStorage.snoozes(appContext),
            System.currentTimeMillis(),
        )
    )

    private fun handleAbsorb(call: MethodCall, result: MethodChannel.Result) {
        val member = call.arguments<Map<String, Any?>>()?.let { parseOccurrence(it) }
        val leadPrayer = call.argument<String>("leadPrayer")
        val leadScheduledAt = call.argument<Number>("leadScheduledAtEpochMillis")?.toLong()
        if (member == null || leadPrayer == null || leadScheduledAt == null) {
            result.error("INVALID_ARGS", "the occurrence and its lead are required", null)
            return
        }
        val lead = OccurrenceKey(leadPrayer, leadScheduledAt, false)
        val absorbed = try {
            MergedAlarms.absorb(appContext, member, lead, System.currentTimeMillis())
        } catch (se: SecurityException) {
            result.error("PERMISSION_DENIED", se.message, null)
            return
        }
        if (absorbed != null) soundLeadInsteadOf(member, absorbed)
        result.success(null)
    }

    private fun soundLeadInsteadOf(member: Occurrence, absorbed: Absorbed) {
        val isSounding = AlarmForegroundService.isRinging &&
            AlarmForegroundService.currentOccurrence().key == member.key
        val successor = absorbed.successor
        val ring = absorbed.ring
        when {
            isSounding && successor != null -> AlarmForegroundService.handOver(appContext, successor)
            ring != null -> ContextCompat.startForegroundService(
                activity,
                Intent(activity, AlarmForegroundService::class.java)
                    .setAction(AlarmForegroundService.ACTION_START)
                    .putOccurrence(ring),
            )
            isSounding -> AlarmForegroundService.silence(appContext, member)
            else -> AlarmForegroundService.refresh(appContext)
        }
    }

    private fun handleSessionCommand(
        call: MethodCall,
        result: MethodChannel.Result,
        step: (RingSession, Long) -> SessionStep,
    ) {
        val prayer = call.argument<String>("prayer")
        val scheduledAt = call.argument<Number>("scheduledAtEpochMillis")?.toLong()
        if (prayer == null || scheduledAt == null) {
            result.error("INVALID_ARGS", "prayer and scheduledAtEpochMillis are required", null)
            return
        }
        val now = System.currentTimeMillis()
        val applied = try {
            RingSessions.apply(appContext, prayer, scheduledAt, now) { step(it, now) }
        } catch (se: SecurityException) {
            result.error("PERMISSION_DENIED", se.message, null)
            return
        }
        // Leaving the challenge starts nothing and must not cut a newer ring off.
        if (applied && call.method != "leaveChallenge") {
            AlarmForegroundService.silence(appContext, Occurrence(prayer, scheduledAt, Strictness.LIGHT))
        }
        // An answered ring must not be offered to the app again.
        if (call.method == "snoozeAlarm" || call.method == "stopRing") {
            PendingTriggers.queue.removeEnded(prayer, isDryRun = false)
        }
        result.success(null)
    }

    private fun activeAlarm(prayer: String?): Map<String, Any>? = ActiveAlarmPolicy.active(
        ringing = if (AlarmForegroundService.isRinging) AlarmForegroundService.currentOccurrence() else null,
        sessions = AlarmStorage.sessions(appContext),
        snoozes = AlarmStorage.snoozes(appContext),
        nowEpochMillis = System.currentTimeMillis(),
        prayer = prayer,
        entries = AlarmStorage.merges(appContext),
    )

    private fun activeAlarms(): List<Map<String, Any>> = ActiveAlarmPolicy.all(
        ringing = if (AlarmForegroundService.isRinging) AlarmForegroundService.currentOccurrence() else null,
        sessions = AlarmStorage.sessions(appContext),
        snoozes = AlarmStorage.snoozes(appContext),
        started = AlarmStorage.started(appContext),
        entries = AlarmStorage.merges(appContext),
        nowEpochMillis = System.currentTimeMillis(),
    )

    private fun handleStartRinging(call: MethodCall, result: MethodChannel.Result) {
        val occurrence = Occurrence(
            prayer = call.argument<String>("prayer") ?: AlarmDefaults.PRAYER,
            scheduledAtEpochMillis = call.argument<Number>("scheduledAtEpochMillis")?.toLong()
                ?: System.currentTimeMillis(),
            strictness = call.argument<String>("strictness") ?: AlarmDefaults.STRICTNESS,
            isDryRun = call.argument<Boolean>("isDryRun") ?: false,
        )
        val intent = Intent(activity, AlarmForegroundService::class.java).apply {
            action = AlarmForegroundService.ACTION_START
            putOccurrence(occurrence)
            putExtra(AlarmExtras.FROM_APP, true)
        }
        ContextCompat.startForegroundService(activity, intent)
        result.success(null)
    }

    private fun stopAlarmService() {
        val intent = Intent(activity, AlarmForegroundService::class.java).apply {
            action = AlarmForegroundService.ACTION_STOP
        }
        activity.startService(intent)
    }

    private fun sendServiceAction(action: String) {
        val intent = Intent(activity, AlarmForegroundService::class.java).apply {
            this.action = action
        }
        activity.startService(intent)
    }

    private fun canUseFullScreenIntent(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            return true
        }
        val manager = activity.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return manager.canUseFullScreenIntent()
    }

    private fun requestFullScreenIntentPermission() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            return
        }
        val intent = Intent(
            Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
            Uri.parse("package:${activity.packageName}"),
        ).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        activity.startActivity(intent)
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        val powerManager = activity.getSystemService(Context.POWER_SERVICE) as PowerManager
        return powerManager.isIgnoringBatteryOptimizations(activity.packageName)
    }

    private fun requestIgnoreBatteryOptimizations() {
        val intent = Intent(
            Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
            Uri.parse("package:${activity.packageName}"),
        ).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        activity.startActivity(intent)
    }

    companion object {
        const val CHANNEL_NAME = "com.elgenius.fajralarm/alarm_platform"
    }
}
