package dev.glitch.alhuda

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.util.Log

class AdhanAlarmReceiver : BroadcastReceiver() {

    companion object {
        const val TAG = "AdhanAlarmReceiver"

        const val ACTION_PRAYER_ALARM = "dev.glitch.alhuda.ACTION_PRAYER_ALARM"
        const val ACTION_PRE_PRAYER_ALARM = "dev.glitch.alhuda.ACTION_PRE_PRAYER_ALARM"
        const val ACTION_UPDATE_NOTIFICATION = "dev.glitch.alhuda.ACTION_UPDATE_NOTIFICATION"
        const val ACTION_STOP_PERSISTENT = "dev.glitch.alhuda.ACTION_STOP_PERSISTENT"
        const val ACTION_RESTORE_PERSISTENT = "dev.glitch.alhuda.ACTION_RESTORE_PERSISTENT"
        const val ACTION_STOP_ADHAN = "dev.glitch.alhuda.ACTION_STOP_ADHAN"

        const val EXTRA_ALARM_ID = "alarm_id"
        const val EXTRA_TYPE = "type"
        const val EXTRA_PRAYER_NAME = "prayer_name"
        const val EXTRA_SOUND_ID = "sound_id"
        const val EXTRA_RAW_RES = "raw_res"
        const val EXTRA_TITLE = "title"
        const val EXTRA_MUADHIN = "muadhin"
        const val EXTRA_VOLUME = "volume"
        const val EXTRA_IS_ALARM_MODE = "is_alarm_mode"
        const val EXTRA_PRE_MINUTES = "pre_prayer_minutes"
        const val EXTRA_TRIGGER_AT_MILLIS = "trigger_at_millis"

        @Volatile
        private var prePrayerPlayer: MediaPlayer? = null
        @Volatile
        private var prePrayerAfd: android.content.res.AssetFileDescriptor? = null
        @Volatile
        private var prePrayerWakeLock: PowerManager.WakeLock? = null
        @Volatile
        private var prePrayerVolumeReceiver: BroadcastReceiver? = null
        @Volatile
        private var prePrayerAppContext: Context? = null
        @Volatile
        private var lastPrePrayerPrayerName: String = ""
        @Volatile
        private var lastPrePrayerTime: Long = 0L
        @Volatile
        private var previousPreAlarmVolume: Int? = null
        @Volatile
        private var prePrayerStartTime: Long = 0L

        fun stopPrePrayerVoice() {
            try {
                prePrayerPlayer?.stop()
                prePrayerPlayer?.release()
            } catch (_: Exception) {}
            prePrayerPlayer = null

            try {
                prePrayerAfd?.close()
            } catch (_: Exception) {}
            prePrayerAfd = null

            try {
                if (prePrayerWakeLock?.isHeld == true) {
                    prePrayerWakeLock?.release()
                }
            } catch (_: Exception) {}
            prePrayerWakeLock = null

            prePrayerVolumeReceiver?.let { receiver ->
                try {
                    prePrayerAppContext?.unregisterReceiver(receiver)
                } catch (_: Exception) {}
            }
            prePrayerVolumeReceiver = null

            try {
                val prevVol = previousPreAlarmVolume
                previousPreAlarmVolume = null
                if (prevVol != null) {
                    val am = prePrayerAppContext?.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                    am?.setStreamVolume(AudioManager.STREAM_ALARM, prevVol, 0)
                }
            } catch (_: Exception) {}

            prePrayerAppContext = null
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        val appContext = context.applicationContext

        // Acquire WakeLock so CPU doesn't sleep while starting service or audio
        val powerManager = appContext.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = try {
            powerManager?.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "Alhuda:AdhanReceiverWakeLock"
            )?.apply {
                setReferenceCounted(false)
                acquire(30_000L) // 30 seconds
            }
        } catch (_: Exception) { null }

        var shouldReleaseWakeLockInFinally = true
        try {
            when (action) {
                ACTION_PRAYER_ALARM -> {
                    val prayerName = intent.getStringExtra(EXTRA_PRAYER_NAME) ?: "الصلاة"
                    val soundId = intent.getStringExtra(EXTRA_SOUND_ID) ?: "qatami"
                    val rawRes = intent.getStringExtra(EXTRA_RAW_RES)
                    val title = intent.getStringExtra(EXTRA_TITLE)
                    val muadhin = intent.getStringExtra(EXTRA_MUADHIN)
                    val volume = intent.getDoubleExtra(EXTRA_VOLUME, 1.0)
                    val isAlarmMode = intent.getBooleanExtra(EXTRA_IS_ALARM_MODE, true)

                    Log.i(TAG, "Adhan exact alarm fired for $prayerName! Starting Foreground Service immediately.")

                    AdhanForegroundService.startAdhan(
                        context = appContext,
                        prayerName = prayerName,
                        soundId = soundId,
                        rawRes = rawRes,
                        title = title,
                        muadhin = muadhin,
                        volume = volume,
                        isAlarmMode = isAlarmMode
                    )
                }

                ACTION_PRE_PRAYER_ALARM -> {
                    val prayerName = intent.getStringExtra(EXTRA_PRAYER_NAME) ?: "الصلاة"
                    val rawRes = intent.getStringExtra(EXTRA_RAW_RES)
                    val volume = intent.getDoubleExtra(EXTRA_VOLUME, 1.0)

                    Log.i(TAG, "Pre-prayer exact voice alarm fired for $prayerName!")

                    playPrePrayerVoice(appContext, prayerName, rawRes, volume)
                }

                ACTION_UPDATE_NOTIFICATION -> {
                    if (AdhanForegroundService.isPlaying) {
                        Log.i(TAG, "Adhan is actively playing; skipping persistent notification update.")
                        return
                    }
                    val prayerName = intent.getStringExtra(EXTRA_PRAYER_NAME) ?: ""
                    val alarmTrigger = intent.getLongExtra(EXTRA_TRIGGER_AT_MILLIS, 0L)
                    val minAfterMillis = maxOf(System.currentTimeMillis(), alarmTrigger)
                    Log.i(TAG, "Notification transition alarm fired for prayer: $prayerName")
                    // Immediately refresh persistent notification natively so next prayer & countdown update even if Flutter is in background
                    AdhanForegroundService.refreshPersistentNotificationToNextPrayer(appContext, minAfterMillis)
                    // Notify Flutter if alive
                    AdhanPlugin.notifyPersistentNotificationUpdate(prayerName, minAfterMillis)
                }

                ACTION_STOP_PERSISTENT -> {
                    Log.i(TAG, "Stop persistent notification action clicked.")
                    val prefs = appContext.getSharedPreferences(AdhanForegroundService.PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit()
                        .putBoolean(AdhanForegroundService.KEY_PERSISTENT_ENABLED, false)
                        .putBoolean("persistent_stopped_by_user_natively", true)
                        .apply()
                    val nm = appContext.getSystemService(Context.NOTIFICATION_SERVICE) as? android.app.NotificationManager
                    nm?.cancel(AdhanForegroundService.NOTIFICATION_ID)
                    AdhanPlugin.notifyPersistentNotificationStopped()
                }

                ACTION_RESTORE_PERSISTENT -> {
                    val prefs = appContext.getSharedPreferences(AdhanForegroundService.PREFS_NAME, Context.MODE_PRIVATE)
                    val isPersistentEnabled = prefs.getBoolean(AdhanForegroundService.KEY_PERSISTENT_ENABLED, true)
                    if (!isPersistentEnabled && !AdhanForegroundService.isPlaying) {
                        return
                    }
                    Log.i(TAG, "Persistent notification dismissed by user. Restoring immediately.")
                    val pendingResult = goAsync()
                    shouldReleaseWakeLockInFinally = false
                    Handler(Looper.getMainLooper()).postDelayed({
                        try {
                            val stillEnabled = prefs.getBoolean(AdhanForegroundService.KEY_PERSISTENT_ENABLED, true)
                            if (AdhanForegroundService.isPlaying) {
                                AdhanForegroundService.repostActiveNotification(appContext)
                            } else if (stillEnabled) {
                                AdhanForegroundService.restorePersistentNotification(appContext)
                            }
                        } catch (e: Exception) {
                            Log.e(TAG, "Error restoring persistent notification: $e")
                        } finally {
                            try {
                                if (wakeLock?.isHeld == true) {
                                    wakeLock.release()
                                }
                            } catch (_: Exception) {}
                            try {
                                pendingResult.finish()
                            } catch (_: Exception) {}
                        }
                    }, 250L)
                }

                ACTION_STOP_ADHAN -> {
                    Log.i(TAG, "Stop adhan broadcast action clicked.")
                    AdhanVolumeManager.stopAdhan(appContext)
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error in AdhanAlarmReceiver.onReceive: $e")
        } finally {
            if (shouldReleaseWakeLockInFinally) {
                try {
                    if (wakeLock?.isHeld == true) {
                        wakeLock.release()
                    }
                } catch (_: Exception) {}
            }
        }
    }

    private fun playPrePrayerVoice(
        context: Context,
        prayerName: String,
        rawResName: String?,
        volume: Double
    ) {
        val now = System.currentTimeMillis()
        if (prePrayerPlayer?.isPlaying == true ||
            (lastPrePrayerPrayerName == prayerName && (now - lastPrePrayerTime) < 30_000L)
        ) {
            Log.i(TAG, "Pre-prayer voice for $prayerName is already playing or triggered recently. Ignoring duplicate.")
            return
        }
        lastPrePrayerPrayerName = prayerName
        lastPrePrayerTime = now

        stopPrePrayerVoice()

        val soundName = rawResName ?: run {
            val key = when (prayerName) {
                "الفجر" -> "fajr"
                "الظهر" -> "dhuhr"
                "العصر" -> "asr"
                "المغرب" -> "maghrib"
                "العشاء" -> "isha"
                else -> "dhuhr"
            }
            "pre_prayer_$key"
        }

        val resId = context.resources.getIdentifier(soundName, "raw", context.packageName)
        if (resId == 0) {
            Log.w(TAG, "Pre-prayer raw resource not found for: $soundName")
            return
        }

        try {
            val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            prePrayerWakeLock = try {
                powerManager?.newWakeLock(
                    PowerManager.PARTIAL_WAKE_LOCK,
                    "Alhuda:PrePrayerVoiceWakeLock"
                )?.apply {
                    setReferenceCounted(false)
                    acquire(15_000L) // 15 seconds
                }
            } catch (_: Exception) { null }

            val afd = context.resources.openRawResourceFd(resId)
            prePrayerAfd = afd
            prePrayerAppContext = context.applicationContext

            try {
                val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                if (audioManager != null && previousPreAlarmVolume == null) {
                    previousPreAlarmVolume = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
                }
            } catch (_: Exception) {}
            val playerVol = AdhanVolumeManager.applyAlarmStreamTarget(context, volume)

            val player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                )
                setWakeMode(context.applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
                setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)

                setVolume(playerVol, playerVol)

                setOnCompletionListener {
                    stopPrePrayerVoice()
                }
                setOnErrorListener { _, _, _ ->
                    stopPrePrayerVoice()
                    true
                }
                prepare()
                start()
            }
            prePrayerPlayer = player
            prePrayerStartTime = System.currentTimeMillis()

            // Register volume receiver to stop pre-prayer if volume button is pressed
            try {
                val receiver = object : BroadcastReceiver() {
                    override fun onReceive(c: Context?, i: Intent?) {
                        val action = i?.action
                        if (action != "android.media.VOLUME_CHANGED_ACTION") return

                        val currentTime = System.currentTimeMillis()
                        if (prePrayerStartTime > 0L && currentTime - prePrayerStartTime < 2000L) return

                        val streamType = i.getIntExtra("android.media.EXTRA_VOLUME_STREAM_TYPE", -1)
                        if (streamType != AudioManager.STREAM_ALARM &&
                            streamType != AudioManager.STREAM_MUSIC &&
                            streamType != AudioManager.STREAM_RING) {
                            return
                        }

                        val newVol = i.getIntExtra("android.media.EXTRA_VOLUME_STREAM_VALUE", -1)
                        val prevVol = i.getIntExtra("android.media.EXTRA_PREV_VOLUME_STREAM_VALUE", -1)
                        if (newVol < 0 || prevVol < 0 || newVol == prevVol) return

                        stopPrePrayerVoice()
                    }
                }
                prePrayerVolumeReceiver = receiver
                val filter = IntentFilter("android.media.VOLUME_CHANGED_ACTION")
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    context.applicationContext.registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
                } else {
                    context.applicationContext.registerReceiver(receiver, filter)
                }
            } catch (_: Exception) {}

        } catch (e: Exception) {
            Log.e(TAG, "Error playing native pre-prayer voice: $e")
            stopPrePrayerVoice()
        }
    }
}
