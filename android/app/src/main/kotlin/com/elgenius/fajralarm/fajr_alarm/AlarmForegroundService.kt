package com.elgenius.fajralarm.fajr_alarm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

class AlarmForegroundService : Service() {
    private var mediaPlayer: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private val handler = Handler(Looper.getMainLooper())
    private var currentVolumeScale = CRESCENDO_START_SCALE
    private var occurrence: Occurrence
        get() = currentOccurrence()
        set(value) = publish(value)
    private val silenceRunnable = Runnable { stopAlarmAndSelf() }
    private val isStrict: Boolean
        get() = Strictness.isStrict(occurrence.strictness)

    private val volumeEnforcerRunnable = object : Runnable {
        override fun run() {
            if (!isRinging) return
            releaseHoldIfChallengeEnded()
            if (!isMuted) {
                if (isStrict) enforceMaxAlarmStreamVolume(applicationContext)
                if (currentVolumeScale < 1.0f) {
                    currentVolumeScale = (currentVolumeScale + CRESCENDO_STEP).coerceAtMost(1.0f)
                    mediaPlayer?.setVolume(currentVolumeScale, currentVolumeScale)
                }
            }
            handler.postDelayed(this, VOLUME_ENFORCE_INTERVAL_MS)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopAlarmAndSelf()
                return START_NOT_STICKY
            }
            ACTION_MUTE -> {
                isMutedByApp = true
                applyVolume()
                return START_STICKY
            }
            ACTION_UNMUTE -> {
                isMutedByApp = false
                applyVolume()
                return START_STICKY
            }
            ACTION_REFRESH -> {
                if (!isRinging) {
                    stopSelf()
                    return START_NOT_STICKY
                }
                enterForeground()
                return if (isStrict) START_STICKY else START_NOT_STICKY
            }
            else -> {
                if (intent == null) {
                    recoverAfterRestart()
                } else {
                    startOrQueue(intent)
                }
                // A medium or light ring is brought back by its follow-up alarm, not by a restart.
                return if (isStrict) START_STICKY else START_NOT_STICKY
            }
        }
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        if (isRinging && isStrict) {
            val relaunchIntent = buildChallengeIntent(applicationContext, occurrence)
            startActivity(relaunchIntent)
        }
    }

    override fun onDestroy() {
        cleanup()
        super.onDestroy()
    }

    private fun startAlarmForeground(fromApp: Boolean = false, keepsAppMute: Boolean = false) {
        isRinging = true
        isMutedByApp = keepsAppMute
        heldBehind = if (fromApp) {
            null
        } else {
            bookkeeping(null) {
                MergedAlarms.blockingChallenge(applicationContext, occurrence, System.currentTimeMillis())
            }
        }
        currentVolumeScale = CRESCENDO_START_SCALE

        acquireWakeLock()
        createNotificationChannel()
        enterForeground()

        startCrescendoPlayback()
        handler.removeCallbacks(volumeEnforcerRunnable)
        handler.post(volumeEnforcerRunnable)
        handler.removeCallbacks(silenceRunnable)
        if (!isStrict) {
            handler.postDelayed(silenceRunnable, RingSessionPolicy.ringDurationMillis(occurrence.strictness))
        }
    }

    // Every startForegroundService call must be answered with startForeground, even when the
    // alarm is already ringing, otherwise Android kills the app for a missed promotion.
    private fun enterForeground() {
        val notification = buildAlarmNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    // A second alarm must neither restart nor stop the ringing one. Every alarm, first or second,
    // is queued for Dart, so one that is silenced along with another still gets shown.
    private fun startOrQueue(intent: Intent) {
        val requested = intent.toOccurrence(System.currentTimeMillis())
        val fromApp = intent.getBooleanExtra(AlarmExtras.FROM_APP, false)
        if (!fromApp) PendingTriggers.queue.offer(payload(requested))
        // A strict alarm keeps ringing unless the requested one absorbed it; a medium or light
        // one gives way to the newer alarm.
        if (isRinging && isStrict && !isAbsorbedBy(requested)) {
            if (fromApp) unmute()
            enterForeground()
        } else {
            val keepsAppMute = !fromApp && isRinging && isMutedByApp &&
                bookkeeping(false) {
                    MergedAlarms.keepsAppMute(applicationContext, occurrence.key, requested.key)
                }
            occurrence = requested
            startAlarmForeground(fromApp, keepsAppMute)
        }
    }

    private fun isAbsorbedBy(lead: Occurrence): Boolean =
        bookkeeping(false) { MergedAlarms.isMember(applicationContext, occurrence.key, lead.key) }

    private fun unmute() {
        heldBehind = null
        isMutedByApp = false
        applyVolume()
    }

    private fun applyVolume() {
        if (!isMuted && isStrict) enforceMaxAlarmStreamVolume(applicationContext)
        val volume = if (isMuted) 0f else currentVolumeScale
        mediaPlayer?.setVolume(volume, volume)
    }

    // A strict alarm waits without a sound only while the challenge hold is renewed, so it can
    // never stay silent after the app dies.
    private fun releaseHoldIfChallengeEnded() {
        if (!isHeld) return
        val now = System.currentTimeMillis()
        // Looked up afresh: a role swap moves the open challenge to another occurrence.
        heldBehind = bookkeeping(null) { MergedAlarms.blockingChallenge(applicationContext, occurrence, now) }
        if (isHeld) return
        acquireWakeLock()
        applyVolume()
        // An abandoned challenge leaves its alarm due, so it now merges with this one.
        bookkeeping(Unit) {
            val decision = MergedAlarms.onFired(applicationContext, occurrence, now)
            if (decision is MergeDecision.Ring) {
                val intent = Intent(this, AlarmForegroundService::class.java)
                    .setAction(ACTION_START)
                    .putOccurrence(decision.lead)
                ContextCompat.startForegroundService(this, intent)
            }
        }
    }

    /** Reading or writing the merge records must never silence or crash a ringing alarm. */
    private fun <T> bookkeeping(fallback: T, block: () -> T): T = try {
        block()
    } catch (error: RuntimeException) {
        Log.e("AlarmForegroundService", "Could not read the merged alarms", error)
        fallback
    }

    private fun recoverAfterRestart() {
        val recovery = ServiceRecoveryPolicy.recover(
            AlarmStorage.started(applicationContext),
            System.currentTimeMillis(),
            AlarmStorage.merges(applicationContext).map { it.member.key }.toSet(),
        )
        (listOf(recovery.ringing) + recovery.waiting).forEach { PendingTriggers.queue.enqueue(payload(it)) }
        occurrence = recovery.ringing
        startAlarmForeground()
    }

    private fun payload(requested: Occurrence) =
        PendingTriggers.payload(applicationContext, requested, System.currentTimeMillis())

    private fun stopAlarmAndSelf() {
        cleanup()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun cleanup() {
        isRinging = false
        isMutedByApp = false
        heldBehind = null
        handler.removeCallbacks(volumeEnforcerRunnable)
        handler.removeCallbacks(silenceRunnable)
        try {
            mediaPlayer?.stop()
        } catch (_: IllegalStateException) {
        }
        mediaPlayer?.release()
        mediaPlayer = null
        if (wakeLock?.isHeld == true) {
            wakeLock?.release()
        }
        wakeLock = null
    }

    private fun acquireWakeLock() {
        if (wakeLock?.isHeld == true) return
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "FajrAlarm::AlarmRingWakeLock",
        ).apply {
            acquire(WAKE_LOCK_TIMEOUT_MS)
        }
    }

    private fun startCrescendoPlayback() {
        mediaPlayer?.release()
        val alarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)

        mediaPlayer = MediaPlayer().apply {
            setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            setDataSource(applicationContext, alarmUri)
            isLooping = true
            prepare()
        }
        applyVolume()
        mediaPlayer?.start()
    }

    private fun createNotificationChannel() {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = NotificationChannel(
            CHANNEL_ID,
            CHANNEL_NAME,
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            setSound(null, null)
            enableVibration(true)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        manager.createNotificationChannel(channel)
    }

    private fun buildAlarmNotification(): Notification {
        val fullScreenIntent = buildChallengeIntent(applicationContext, occurrence)
        val fullScreenPendingIntent = PendingIntent.getActivity(
            this,
            REQUEST_CODE_FULL_SCREEN,
            fullScreenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(notificationTitle())
            .setContentText(getString(R.string.alarm_text))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setFullScreenIntent(fullScreenPendingIntent, true)
            .setContentIntent(fullScreenPendingIntent)
        if (!isStrict) addSessionActions(builder)
        return builder.build()
    }

    private fun notificationTitle(): String {
        val prayers = bookkeeping(listOf(occurrence.prayer)) {
            MergedAlarms.groupPrayers(applicationContext, occurrence)
        }
        return AlarmTitles.of(this, occurrence.prayer, prayers)
    }

    private fun addSessionActions(builder: NotificationCompat.Builder) {
        builder.addAction(0, getString(R.string.alarm_action_stop), sessionAction(AlarmReceiver.ACTION_STOP_RING, 4003))
        val session = RingSessions.find(applicationContext, occurrence.key)
        if (session == null || RingSessionPolicy.canSnooze(session)) {
            builder.addAction(0, getString(R.string.alarm_action_snooze), sessionAction(AlarmReceiver.ACTION_SNOOZE, 4004))
        }
    }

    private fun sessionAction(action: String, requestCode: Int): PendingIntent = PendingIntent.getBroadcast(
        this,
        requestCode,
        Intent(this, AlarmReceiver::class.java).setAction(action).putOccurrence(occurrence),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    companion object {
        const val ACTION_START = "com.elgenius.fajralarm.action.START_ALARM"
        const val ACTION_STOP = "com.elgenius.fajralarm.action.STOP_ALARM"
        const val ACTION_MUTE = "com.elgenius.fajralarm.action.MUTE_ALARM"
        const val ACTION_UNMUTE = "com.elgenius.fajralarm.action.UNMUTE_ALARM"
        const val ACTION_REFRESH = "com.elgenius.fajralarm.action.REFRESH_ALARM"
        const val EXTRA_ALARM_RINGING = "extra_alarm_ringing"

        private const val CHANNEL_ID = "fajr_alarm_ringing_channel"
        private const val CHANNEL_NAME = "Fajr Alarm Ringing"
        private const val NOTIFICATION_ID = 4001
        private const val REQUEST_CODE_FULL_SCREEN = 4002
        private const val VOLUME_ENFORCE_INTERVAL_MS = 1_000L
        private const val WAKE_LOCK_TIMEOUT_MS = 10 * 60 * 1_000L
        private const val CRESCENDO_START_SCALE = 0.15f
        private const val CRESCENDO_STEP = 0.10f

        @Volatile
        var isRinging: Boolean = false
            private set

        @Volatile
        var currentIsDryRun: Boolean = false
            private set

        @Volatile
        var currentPrayer: String = AlarmDefaults.PRAYER
            private set

        @Volatile
        var currentScheduledAt: Long = 0L
            private set

        @Volatile
        var currentStrictness: String = AlarmDefaults.STRICTNESS
            private set

        /** Stops the sound if [occurrence] is the one ringing. */
        fun silence(context: Context, occurrence: Occurrence) {
            if (!isRinging || currentOccurrence().key != occurrence.key) return
            context.startService(
                Intent(context, AlarmForegroundService::class.java).setAction(ACTION_STOP),
            )
        }

        fun currentOccurrence() =
            Occurrence(currentPrayer, currentScheduledAt, currentStrictness, currentIsDryRun)

        private fun publish(occurrence: Occurrence) {
            currentPrayer = occurrence.prayer
            currentScheduledAt = occurrence.scheduledAtEpochMillis
            currentStrictness = occurrence.strictness
            currentIsDryRun = occurrence.isDryRun
        }

        /**
         * Renames the ringing alarm after a role swap: its sound, mute and hold go on as they were.
         * The name changes at once, so a command for the new lead that follows finds it ringing.
         */
        fun handOver(context: Context, lead: Occurrence) {
            publish(lead)
            refresh(context)
        }

        /** Rebuilds the notification after the group of the ringing alarm changed. */
        fun refresh(context: Context) {
            if (!isRinging) return
            context.startService(
                Intent(context, AlarmForegroundService::class.java).setAction(ACTION_REFRESH),
            )
        }

        @Volatile
        private var isMutedByApp: Boolean = false

        /** The open challenge the ringing alarm waits behind without a sound. */
        @Volatile
        private var heldBehind: OccurrenceKey? = null

        val isHeld: Boolean
            get() = heldBehind != null

        val isMuted: Boolean
            get() = isMutedByApp || isHeld

        fun enforceMaxAlarmStreamVolume(context: Context) {
            val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val maxVolume = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            val currentVolume = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
            if (currentVolume < maxVolume) {
                audioManager.setStreamVolume(AudioManager.STREAM_ALARM, maxVolume, 0)
            }
        }

        fun buildChallengeIntent(context: Context, occurrence: Occurrence): Intent {
            return Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_ALARM_RINGING, true)
                putOccurrence(occurrence)
            }
        }
    }
}
