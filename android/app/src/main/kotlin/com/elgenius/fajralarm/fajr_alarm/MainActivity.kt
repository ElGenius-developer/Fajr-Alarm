package com.elgenius.fajralarm.fajr_alarm

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.view.KeyEvent
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var alarmPlatformChannel: MethodChannel? = null
    private var barcodeDecoderPlugin: BarcodeDecoderPlugin? = null
    private val triggerReceiver = TriggerReceiver(::forward)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setShowWhenLocked(true)
        setTurnScreenOn(true)
        val launchedByAlarm = isAlarmLaunch(intent)
        captureAlarmTrigger(intent, forwardImmediately = false)
        if (savedInstanceState == null && !launchedByAlarm) {
            requestNotificationPermissionIfMissing()
        }
    }

    override fun onResume() {
        super.onResume()
        PendingTriggers.queue.appInFront = triggerReceiver
    }

    override fun onPause() {
        if (PendingTriggers.queue.appInFront === triggerReceiver) PendingTriggers.queue.appInFront = null
        super.onPause()
    }

    // A trigger Dart takes leaves the queue; one it does not take is read from there later.
    private fun forward(payload: TriggerPayload, onDelivered: () -> Unit) {
        alarmPlatformChannel?.invokeMethod(
            "onAlarmTriggered",
            payload.toMap(),
            object : MethodChannel.Result {
                override fun success(result: Any?) = onDelivered()

                override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) = Unit

                override fun notImplemented() = Unit
            },
        )
    }

    // After a first denial Android still shows the dialog next time, so only a
    // permanent denial (no rationale) or notifications switched off at the app
    // level while the permission is granted needs the settings screen.
    private fun shouldSendToNotificationSettings(): Boolean {
        if (OnboardingPermissionsPlugin.areNotificationsEnabled(this)) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        val permission = Manifest.permission.POST_NOTIFICATIONS
        val granted = ContextCompat.checkSelfPermission(this, permission) ==
            PackageManager.PERMISSION_GRANTED
        return granted || !ActivityCompat.shouldShowRequestPermissionRationale(this, permission)
    }

    private fun isAlarmLaunch(intent: Intent?): Boolean {
        return AlarmForegroundService.isRinging ||
            intent?.getBooleanExtra(AlarmForegroundService.EXTRA_ALARM_RINGING, false) == true
    }

    // Without POST_NOTIFICATIONS (Android 13+) the ringing notification and its
    // full-screen intent are suppressed, so the alarm plays with no UI at all.
    // Asked on launch because users who finished onboarding before this
    // permission was added never pass through the gate again. A scheduled
    // alarm means onboarding is done, so new users are asked in the gate only.
    // A denial here is left alone; the settings permission card shows the gap.
    private fun requestNotificationPermissionIfMissing() {
        if (!AlarmStorage.hasScheduledAlarms(applicationContext)) return
        val missing = OnboardingPermissionsPlugin.missingRuntimePermissions(this)
            .filter { it != Manifest.permission.CAMERA }
        if (missing.isNotEmpty()) {
            ActivityCompat.requestPermissions(
                this,
                missing.toTypedArray(),
                REQUEST_CODE_NOTIFICATIONS,
            )
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureAlarmTrigger(intent, forwardImmediately = true)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            AlarmPlatformPlugin.CHANNEL_NAME,
        )
        alarmPlatformChannel = channel
        channel.setMethodCallHandler(
            AlarmPlatformPlugin(
                activity = this,
                consumePendingTrigger = {
                    (PendingTriggers.queue.poll() ?: ringingPayload())?.toMap()
                },
            ),
        )

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            OnboardingPermissionsPlugin.CHANNEL_NAME,
        ).setMethodCallHandler(
            OnboardingPermissionsPlugin(
                activity = this,
                onRequestRuntimePermissions = { result, permissions ->
                    pendingPermissionResult?.error(
                        "CANCELLED",
                        "Replaced by newer permission request",
                        null,
                    )
                    pendingPermissionResult = result
                    ActivityCompat.requestPermissions(
                        this,
                        permissions.toTypedArray(),
                        REQUEST_CODE_RUNTIME_PERMISSIONS,
                    )
                },
            ),
        )

        val decoderPlugin = BarcodeDecoderPlugin()
        barcodeDecoderPlugin = decoderPlugin
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BarcodeDecoderPlugin.CHANNEL_NAME,
        ).setMethodCallHandler(decoderPlugin)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        alarmPlatformChannel = null
        barcodeDecoderPlugin?.dispose()
        barcodeDecoderPlugin = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_CODE_RUNTIME_PERMISSIONS) {
            if (shouldSendToNotificationSettings()) {
                OnboardingPermissionsPlugin.openAppNotificationSettings(this)
            }
            val result = pendingPermissionResult
            pendingPermissionResult = null
            result?.success(OnboardingPermissionsPlugin.buildStatusMap(this))
        }
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (AlarmForegroundService.isRinging &&
            Strictness.isStrict(AlarmForegroundService.currentStrictness) &&
            isVolumeHardwareKey(keyCode)
        ) {
            if (!AlarmForegroundService.isMuted) {
                AlarmForegroundService.enforceMaxAlarmStreamVolume(applicationContext)
            }
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    private fun captureAlarmTrigger(intent: Intent?, forwardImmediately: Boolean) {
        if (intent?.getBooleanExtra(AlarmForegroundService.EXTRA_ALARM_RINGING, false) != true) {
            return
        }
        val now = System.currentTimeMillis()
        val occurrence = intent.toOccurrence(now)
        intent.removeExtra(AlarmForegroundService.EXTRA_ALARM_RINGING)
        intent.removeExtra(AlarmExtras.IS_DRY_RUN)
        intent.removeExtra(AlarmExtras.PRAYER)
        intent.removeExtra(AlarmExtras.SCHEDULED_AT)
        intent.removeExtra(AlarmExtras.STRICTNESS)
        val payload = PendingTriggers.payload(applicationContext, occurrence, now)
        PendingTriggers.queue.enqueue(payload)
        if (forwardImmediately) forward(payload) { PendingTriggers.queue.remove(payload.key) }
    }

    private fun ringingPayload(): TriggerPayload? {
        if (!AlarmForegroundService.isRinging) return null
        return PendingTriggers.payload(
            applicationContext,
            AlarmForegroundService.currentOccurrence(),
            System.currentTimeMillis(),
        )
    }

    private fun isVolumeHardwareKey(keyCode: Int): Boolean {
        return keyCode == KeyEvent.KEYCODE_VOLUME_DOWN ||
            keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
            keyCode == KeyEvent.KEYCODE_VOLUME_MUTE
    }

    companion object {
        private const val REQUEST_CODE_RUNTIME_PERMISSIONS = 4102
        private const val REQUEST_CODE_NOTIFICATIONS = 4103
    }
}

/**
 * Handles MethodChannel calls for `com.elgenius.fajralarm/onboarding_permissions`.
 */
class OnboardingPermissionsPlugin(
    private val activity: Activity,
    private val onRequestRuntimePermissions: (MethodChannel.Result, List<String>) -> Unit,
) : MethodChannel.MethodCallHandler {

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkPermissions" -> result.success(buildStatusMap(activity))
            "requestPermissions" -> handleRequestPermissions(result)
            else -> result.notImplemented()
        }
    }

    private fun handleRequestPermissions(result: MethodChannel.Result) {
        val missing = missingRuntimePermissions(activity)
        if (missing.isNotEmpty()) {
            onRequestRuntimePermissions(result, missing)
            return
        }
        if (!areNotificationsEnabled(activity)) {
            openAppNotificationSettings(activity)
        } else if (!canUseFullScreenIntent(activity) && Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            launchPackageSettings(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT)
        } else if (!isIgnoringBatteryOptimizations(activity)) {
            launchPackageSettings(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
        } else if (!canScheduleExactAlarms(activity) && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            launchPackageSettings(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
        }
        result.success(buildStatusMap(activity))
    }

    private fun launchPackageSettings(action: String) {
        val intent = Intent(
            action,
            Uri.fromParts("package", activity.packageName, null),
        ).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        try {
            activity.startActivity(intent)
        } catch (_: ActivityNotFoundException) {
            // Device OEM does not expose the settings activity directly.
        }
    }

    companion object {
        const val CHANNEL_NAME = "com.elgenius.fajralarm/onboarding_permissions"

        fun buildStatusMap(context: Context): Map<String, Boolean> {
            return mapOf(
                "fullScreenIntentGranted" to canUseFullScreenIntent(context),
                "batteryOptimizationIgnored" to isIgnoringBatteryOptimizations(context),
                "cameraGranted" to hasCameraPermission(context),
                "alarmPermissionGranted" to canScheduleExactAlarms(context),
                "notificationsGranted" to areNotificationsEnabled(context),
            )
        }

        fun missingRuntimePermissions(context: Context): List<String> {
            val required = buildList {
                add(Manifest.permission.CAMERA)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    add(Manifest.permission.POST_NOTIFICATIONS)
                }
            }
            return required.filter {
                ContextCompat.checkSelfPermission(context, it) != PackageManager.PERMISSION_GRANTED
            }
        }

        fun areNotificationsEnabled(context: Context): Boolean {
            return NotificationManagerCompat.from(context).areNotificationsEnabled()
        }

        // Once the user denies the dialog twice Android stops showing it, so
        // the app notification screen is the only way left to turn them on.
        fun openAppNotificationSettings(context: Context) {
            val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
            try {
                context.startActivity(intent)
            } catch (_: ActivityNotFoundException) {
                // OEM hides the screen; the status map still reports the gap.
            }
        }

        private fun hasCameraPermission(context: Context): Boolean {
            return ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.CAMERA,
            ) == PackageManager.PERMISSION_GRANTED
        }

        private fun canUseFullScreenIntent(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                return true
            }
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            return manager.canUseFullScreenIntent()
        }

        private fun isIgnoringBatteryOptimizations(context: Context): Boolean {
            val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            return powerManager.isIgnoringBatteryOptimizations(context.packageName)
        }

        private fun canScheduleExactAlarms(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                return true
            }
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            return alarmManager.canScheduleExactAlarms()
        }
    }
}
