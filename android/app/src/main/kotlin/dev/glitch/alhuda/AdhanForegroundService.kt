package dev.glitch.alhuda

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.BitmapFactory
import android.graphics.Color
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import android.view.KeyEvent
import androidx.core.app.NotificationCompat
import org.json.JSONObject
import java.lang.ref.WeakReference

class AdhanForegroundService : Service() {

    companion object {
        const val PERSISTENT_CHANNEL_ID = "alhuda_persistent_prayer_channel_v1"
        const val ACTIVE_ADHAN_CHANNEL_ID = "adhan_active_alarm_channel_v1"
        const val NOTIFICATION_ID = 8888

        const val ACTION_START_ADHAN = "dev.glitch.alhuda.ACTION_START_ADHAN"
        const val ACTION_STOP_ADHAN = "dev.glitch.alhuda.ACTION_STOP_ADHAN"
        const val BROADCAST_ADHAN_STOPPED = "dev.glitch.alhuda.ADHAN_STOPPED"

        const val EXTRA_PRAYER_NAME = "prayer_name"
        const val EXTRA_SOUND_ID = "sound_id"
        const val EXTRA_RAW_RES = "raw_res"
        const val EXTRA_TITLE = "title"
        const val EXTRA_MUADHIN = "muadhin"
        const val EXTRA_VOLUME = "volume"
        const val EXTRA_IS_ALARM_MODE = "is_alarm_mode"

        const val PREFS_NAME = "dev.glitch.alhuda.alarm_prefs"
        const val KEY_PERSISTENT_ENABLED = "is_persistent_notification_enabled"
        const val KEY_LAST_PERSISTENT_JSON = "last_persistent_notif_json"

        @Volatile
        var isPlaying: Boolean = false
            private set

        @Volatile
        var currentPrayerName: String = ""
            private set

        @Volatile
        var currentMuadhin: String = ""
            private set

        @Volatile
        var currentTitle: String = ""
            private set

        @Volatile
        var lastStartTimeMillis: Long = 0L
            private set

        @Volatile
        private var activeServiceInstance: WeakReference<AdhanForegroundService>? = null

        fun updateLiveVolume(context: Context, volumePercent: Double): Double {
            if (!isPlaying) return volumePercent.coerceIn(0.1, 1.0)
            val service = activeServiceInstance?.get() ?: return volumePercent.coerceIn(0.1, 1.0)
            val playerVol = service.applyAlarmStreamVolume(volumePercent)
            try {
                service.mediaPlayer?.setVolume(playerVol, playerVol)
            } catch (_: Exception) {}
            return playerVol.toDouble()
        }

        fun startAdhan(
            context: Context,
            prayerName: String,
            soundId: String,
            rawRes: String? = null,
            title: String? = null,
            muadhin: String? = null,
            volume: Double = 0.5,
            isAlarmMode: Boolean = true
        ) {
            if (isPlaying && currentPrayerName == prayerName && (System.currentTimeMillis() - lastStartTimeMillis) < 10_000L) {
                return
            }
            val intent = Intent(context, AdhanForegroundService::class.java).apply {
                action = ACTION_START_ADHAN
                putExtra(EXTRA_PRAYER_NAME, prayerName)
                putExtra(EXTRA_SOUND_ID, soundId)
                putExtra(EXTRA_RAW_RES, rawRes)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_MUADHIN, muadhin)
                putExtra(EXTRA_VOLUME, volume)
                putExtra(EXTRA_IS_ALARM_MODE, isAlarmMode)
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (e: Exception) {
                try {
                    context.startService(intent)
                } catch (_: Exception) {}
            }
        }

        fun stopAdhan(context: Context) {
            val intent = Intent(context, AdhanForegroundService::class.java).apply {
                action = ACTION_STOP_ADHAN
            }
            try {
                context.startService(intent)
            } catch (_: Exception) {}
        }

        private fun ensurePersistentChannel(nm: NotificationManager) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                if (nm.getNotificationChannel(PERSISTENT_CHANNEL_ID) == null) {
                    val channel = NotificationChannel(
                        PERSISTENT_CHANNEL_ID,
                        "إشعار مواقيت الصلاة الدائم",
                        NotificationManager.IMPORTANCE_LOW
                    ).apply {
                        description = "عرض الصلاة القادمة والوقت المتبقي بشكل دائم في الإشعارات"
                        setSound(null, null)
                        enableVibration(false)
                        lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
                    }
                    nm.createNotificationChannel(channel)
                }
            }
        }

        private fun createOpenAppPendingIntent(appContext: Context): PendingIntent? {
            val openIntent = appContext.packageManager.getLaunchIntentForPackage(appContext.packageName)?.apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            } ?: return null
            return PendingIntent.getActivity(
                appContext,
                2,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun createStopPersistentPendingIntent(appContext: Context): PendingIntent {
            val stopPersistentIntent = Intent(appContext, AdhanAlarmReceiver::class.java).apply {
                action = AdhanAlarmReceiver.ACTION_STOP_PERSISTENT
            }
            return PendingIntent.getBroadcast(
                appContext,
                3,
                stopPersistentIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun createRestorePersistentPendingIntent(appContext: Context): PendingIntent {
            val restoreIntent = Intent(appContext, AdhanAlarmReceiver::class.java).apply {
                action = AdhanAlarmReceiver.ACTION_RESTORE_PERSISTENT
            }
            return PendingIntent.getBroadcast(
                appContext,
                4,
                restoreIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun createStopAdhanBroadcastPendingIntent(appContext: Context): PendingIntent {
            val stopIntent = Intent(appContext, AdhanAlarmReceiver::class.java).apply {
                action = AdhanAlarmReceiver.ACTION_STOP_ADHAN
            }
            return PendingIntent.getBroadcast(
                appContext,
                5,
                stopIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun applyPersistentFlags(notification: Notification): Notification {
            notification.flags = notification.flags or
                Notification.FLAG_NO_CLEAR or
                Notification.FLAG_ONGOING_EVENT
            return notification
        }

        fun buildActiveAdhanNotification(
            context: Context,
            prayerName: String
        ): Notification {
            val appContext = context.applicationContext
            val (collapsedText, expandedBigText) = AdhanAlarmScheduler.buildPersistentBody(
                appContext,
                System.currentTimeMillis(),
                prayerName
            )

            val stopIntent = Intent(appContext, AdhanForegroundService::class.java).apply {
                action = ACTION_STOP_ADHAN
            }
            val stopPendingIntent = PendingIntent.getService(
                appContext,
                1,
                stopIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val openPendingIntent = createOpenAppPendingIntent(appContext)
            val restorePendingIntent = createRestorePersistentPendingIntent(appContext)

            val notifTitle = if (prayerName.isNotEmpty() && prayerName != "الصلاة") {
                "📢 حان الآن: صلاة $prayerName"
            } else {
                "📢 حان الآن موعد الصلاة"
            }

            val largeIconBitmap = try {
                BitmapFactory.decodeResource(appContext.resources, R.mipmap.ic_launcher)
            } catch (_: Exception) { null }

            val builder = NotificationCompat.Builder(appContext, ACTIVE_ADHAN_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(notifTitle)
                .setContentText(collapsedText)
                .setSubText("حان وقت الأذان")
                .setColor(Color.parseColor("#5D4037"))
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setOngoing(true)
                .setAutoCancel(false)
                .setOnlyAlertOnce(true)
                .setDeleteIntent(restorePendingIntent)

            if (largeIconBitmap != null) {
                builder.setLargeIcon(largeIconBitmap)
            }

            if (openPendingIntent != null) {
                builder.setContentIntent(openPendingIntent)
                builder.addAction(0, "فتح التطبيق", openPendingIntent)
            }
            builder.addAction(0, "إيقاف الأذان", stopPendingIntent)

            builder.setStyle(
                NotificationCompat.BigTextStyle()
                    .bigText(expandedBigText)
                    .setBigContentTitle(notifTitle)
                    .setSummaryText("حان وقت الأذان")
            )

            return applyPersistentFlags(builder.build())
        }

        fun repostActiveNotification(context: Context) {
            if (!isPlaying) return
            try {
                val appContext = context.applicationContext
                val nm = appContext.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
                val notification = buildActiveAdhanNotification(appContext, currentPrayerName)
                nm.notify(NOTIFICATION_ID, notification)
            } catch (e: Exception) {
                Log.e("AdhanForegroundService", "Error reposting active adhan notification: $e")
            }
        }

        private fun postPersistentNotification(
            appContext: Context,
            title: String,
            subText: String,
            collapsedText: String,
            expandedBigText: String,
            targetTimeMillis: Long,
            enableChronometer: Boolean,
            shouldCountDown: Boolean,
            isNegativeCounter: Boolean,
            progressPercent: Int = 0,
            showProgressBar: Boolean = false
        ): Boolean {
            val nm = appContext.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return false
            ensurePersistentChannel(nm)

            val openPendingIntent = createOpenAppPendingIntent(appContext)
            val restorePendingIntent = createRestorePersistentPendingIntent(appContext)

            val largeIconBitmap = try {
                BitmapFactory.decodeResource(appContext.resources, R.mipmap.ic_launcher)
            } catch (_: Exception) { null }

            val builder = NotificationCompat.Builder(appContext, PERSISTENT_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(title)
                .setContentText(collapsedText)
                .setSubText(subText)
                .setColor(Color.parseColor("#5D4037"))
                .setCategory(NotificationCompat.CATEGORY_STATUS)
                .setPriority(NotificationCompat.PRIORITY_LOW)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setOngoing(true)
                .setAutoCancel(false)
                .setOnlyAlertOnce(true)
                .setShowWhen(true)
                .setWhen(targetTimeMillis)
                .setDeleteIntent(restorePendingIntent)

            if (enableChronometer) {
                builder.setUsesChronometer(true)
                builder.setChronometerCountDown(shouldCountDown)
            }

            if (showProgressBar) {
                builder.setProgress(100, progressPercent.coerceIn(0, 100), false)
            }

            if (largeIconBitmap != null) {
                builder.setLargeIcon(largeIconBitmap)
            }

            if (openPendingIntent != null) {
                builder.setContentIntent(openPendingIntent)
                builder.addAction(0, "فتح التطبيق", openPendingIntent)
            }

            if (isNegativeCounter) {
                builder.addAction(0, "إيقاف الأذان", createStopAdhanBroadcastPendingIntent(appContext))
            } else {
                builder.addAction(0, "إيقاف الإشعار", createStopPersistentPendingIntent(appContext))
            }

            builder.setStyle(
                NotificationCompat.BigTextStyle()
                    .bigText(expandedBigText)
                    .setBigContentTitle(title)
                    .setSummaryText(subText)
            )

            val notification = applyPersistentFlags(builder.build())
            nm.notify(NOTIFICATION_ID, notification)
            return true
        }

        fun showPersistentPrayerNotification(
            context: Context,
            prayerName: String,
            prayerTimeMillis: Long,
            isNegativeCounter: Boolean,
            hijriDate: String,
            expandedSchedule: String? = null,
            progressPercent: Int = 0,
            showProgressBar: Boolean = false
        ): Boolean {
            return try {
                val appContext = context.applicationContext
                val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val isPersistentEnabled = prefs.getBoolean(KEY_PERSISTENT_ENABLED, true)
                if (!isPersistentEnabled && !isNegativeCounter && !isPlaying) {
                    cancelPersistentNotification(appContext)
                    return true
                }

                // Cache latest parameters so restore works even before 7-day schedule is saved
                try {
                    val json = JSONObject().apply {
                        put("prayerName", prayerName)
                        put("prayerTimeMillis", prayerTimeMillis)
                        put("isNegativeCounter", isNegativeCounter)
                        put("hijriDate", hijriDate)
                        put("expandedSchedule", expandedSchedule ?: "")
                        put("progressPercent", progressPercent)
                        put("showProgressBar", showProgressBar)
                    }
                    prefs.edit().putString(KEY_LAST_PERSISTENT_JSON, json.toString()).apply()
                } catch (_: Exception) {}

                val formattedTime = AdhanAlarmScheduler.formatPrayerTime(prayerTimeMillis)
                val title = when {
                    isNegativeCounter -> "📢 حان الآن: صلاة $prayerName ($formattedTime)"
                    prayerName == "الشروق" -> "🌅 موعد الشروق • $formattedTime"
                    else -> "🕌 صلاة $prayerName • $formattedTime"
                }
                val subText = when {
                    isNegativeCounter -> "حان وقت الصلاة"
                    prayerName == "الشروق" -> "موعد الشروق"
                    else -> "الصلاة القادمة"
                }
                val body = if (hijriDate.isNotEmpty()) {
                    "📅 $hijriDate"
                } else {
                    "تطبيق الهُدى - مواقيت الصلاة"
                }
                val bigText = if (!expandedSchedule.isNullOrEmpty()) {
                    "$body\n\n$expandedSchedule"
                } else {
                    body
                }

                val nowMillis = System.currentTimeMillis()
                val isPast = nowMillis > prayerTimeMillis
                val shouldCountDown = !isNegativeCounter && !isPast
                val enableChronometer = isNegativeCounter || !isPast

                postPersistentNotification(
                    appContext = appContext,
                    title = title,
                    subText = subText,
                    collapsedText = body,
                    expandedBigText = bigText,
                    targetTimeMillis = prayerTimeMillis,
                    enableChronometer = enableChronometer,
                    shouldCountDown = shouldCountDown,
                    isNegativeCounter = isNegativeCounter,
                    progressPercent = progressPercent,
                    showProgressBar = showProgressBar
                )
            } catch (e: Exception) {
                Log.e("AdhanForegroundService", "Error showing persistent prayer notification: $e")
                false
            }
        }

        fun cancelPersistentNotification(context: Context) {
            if (isPlaying) return
            try {
                val nm = context.applicationContext.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                nm?.cancel(NOTIFICATION_ID)
            } catch (_: Exception) {}
        }

        fun restorePersistentNotification(context: Context) {
            val appContext = context.applicationContext
            if (isPlaying) {
                repostActiveNotification(appContext)
                return
            }
            val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val isPersistentEnabled = prefs.getBoolean(KEY_PERSISTENT_ENABLED, true)
            if (!isPersistentEnabled) return

            val nextPrayer = AdhanAlarmScheduler.getNextPrayer(appContext, System.currentTimeMillis())
            if (nextPrayer != null) {
                refreshPersistentNotificationToNextPrayer(appContext)
                return
            }

            // Fallback to cached Dart notification parameters if 7-day schedule is not populated yet
            val cachedJson = prefs.getString(KEY_LAST_PERSISTENT_JSON, null)
            if (!cachedJson.isNullOrEmpty()) {
                try {
                    val obj = JSONObject(cachedJson)
                    val shown = showPersistentPrayerNotification(
                        context = appContext,
                        prayerName = obj.optString("prayerName", ""),
                        prayerTimeMillis = obj.optLong("prayerTimeMillis", System.currentTimeMillis()),
                        isNegativeCounter = false,
                        hijriDate = obj.optString("hijriDate", ""),
                        expandedSchedule = obj.optString("expandedSchedule", "").ifEmpty { null },
                        progressPercent = obj.optInt("progressPercent", 0),
                        showProgressBar = obj.optBoolean("showProgressBar", false)
                    )
                    if (shown) return
                } catch (_: Exception) {}
            }

            refreshPersistentNotificationToNextPrayer(appContext)
        }

        fun refreshPersistentNotificationToNextPrayer(
            context: Context,
            minAfterMillis: Long = System.currentTimeMillis()
        ) {
            try {
                if (isPlaying) return
                val appContext = context.applicationContext
                val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val isPersistentEnabled = prefs.getBoolean(KEY_PERSISTENT_ENABLED, true)
                if (!isPersistentEnabled) return

                val nextPrayer = AdhanAlarmScheduler.getNextPrayer(appContext, minAfterMillis)

                val title: String
                val subText: String
                val targetTime: Long
                val countChronometer: Boolean

                if (nextPrayer != null) {
                    val pName = nextPrayer.prayerName
                    val fTime = AdhanAlarmScheduler.formatPrayerTime(nextPrayer.triggerAtMillis)
                    title = if (pName == "الشروق") {
                        "🌅 موعد الشروق • $fTime"
                    } else {
                        "🕌 صلاة $pName • $fTime"
                    }
                    subText = if (pName == "الشروق") "موعد الشروق" else "الصلاة القادمة"
                    targetTime = nextPrayer.triggerAtMillis
                    countChronometer = true
                } else {
                    title = "🕌 مواقيت الصلاة"
                    subText = "الصلاة القادمة"
                    targetTime = System.currentTimeMillis()
                    countChronometer = false
                }

                val (collapsedText, expandedBigText) = AdhanAlarmScheduler.buildPersistentBody(
                    appContext,
                    nextPrayer?.triggerAtMillis ?: minAfterMillis,
                    nextPrayer?.prayerName
                )

                postPersistentNotification(
                    appContext = appContext,
                    title = title,
                    subText = subText,
                    collapsedText = collapsedText,
                    expandedBigText = expandedBigText,
                    targetTimeMillis = targetTime,
                    enableChronometer = countChronometer,
                    shouldCountDown = countChronometer,
                    isNegativeCounter = false
                )
            } catch (e: Exception) {
                Log.e("AdhanForegroundService", "Error refreshing persistent notification to next prayer: $e")
            }
        }
    }

    private var mediaPlayer: MediaPlayer? = null
    private var assetFileDescriptor: android.content.res.AssetFileDescriptor? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var volumeReceiver: BroadcastReceiver? = null
    private var mediaSession: MediaSession? = null
    private var audioFocusRequest: Any? = null
    private var playbackStartTime: Long = 0L
    @Volatile
    private var lastInternalVolumeChangeTime: Long = 0L
    private var previousAlarmVolume: Int? = null
    private var isStopped: Boolean = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        if (action == ACTION_STOP_ADHAN) {
            handleStop()
            stopSelf()
            return START_NOT_STICKY
        }

        if (action == ACTION_START_ADHAN) {
            val prayerName = intent.getStringExtra(EXTRA_PRAYER_NAME) ?: "الصلاة"
            val soundId = intent.getStringExtra(EXTRA_SOUND_ID) ?: "qatami"
            val rawRes = intent.getStringExtra(EXTRA_RAW_RES)
            val title = intent.getStringExtra(EXTRA_TITLE)
            val muadhin = intent.getStringExtra(EXTRA_MUADHIN)
            val volume = intent.getDoubleExtra(EXTRA_VOLUME, 0.5)
            val isAlarmMode = intent.getBooleanExtra(EXTRA_IS_ALARM_MODE, true)

            handleStart(
                prayerName = prayerName,
                soundId = soundId,
                rawRes = rawRes,
                title = title,
                muadhin = muadhin,
                volume = volume,
                isAlarmMode = isAlarmMode
            )
            return START_NOT_STICKY
        }

        return START_NOT_STICKY
    }

    private fun handleStart(
        prayerName: String,
        soundId: String,
        rawRes: String?,
        title: String?,
        muadhin: String?,
        volume: Double,
        isAlarmMode: Boolean
    ) {
        // If this exact prayer is already actively playing and started recently, ignore duplicate trigger
        if (isPlaying && mediaPlayer?.isPlaying == true && currentPrayerName == prayerName && (System.currentTimeMillis() - playbackStartTime) < 10_000L) {
            return
        }

        // Clean any previous playback player without firing stop broadcast
        try {
            if (mediaPlayer?.isPlaying == true) {
                mediaPlayer?.stop()
            }
            mediaPlayer?.release()
        } catch (_: Exception) {}
        mediaPlayer = null
        try {
            assetFileDescriptor?.close()
        } catch (_: Exception) {}
        assetFileDescriptor = null

        // Clean up legacy adhan notification channels and IDs if any exist
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            nm?.cancel(9999)
            nm?.cancel(9991)
            nm?.cancel(7777)
            nm?.cancel(0)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                nm?.deleteNotificationChannel("adhan_alarm_high_priority_v1")
                nm?.deleteNotificationChannel("adhan_alarm_channel_v9")
                nm?.deleteNotificationChannel("adhan_control_channel_v7")
            }
        } catch (_: Exception) {}

        isPlaying = true
        isStopped = false
        activeServiceInstance = WeakReference(this)
        currentPrayerName = prayerName
        currentMuadhin = muadhin ?: ""
        currentTitle = title ?: ""
        playbackStartTime = System.currentTimeMillis()
        lastStartTimeMillis = playbackStartTime

        // 1. Acquire CPU WakeLock safely so CPU never goes to sleep during Adhan audio
        try {
            val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager
            wakeLock = try {
                powerManager?.newWakeLock(
                    PowerManager.PARTIAL_WAKE_LOCK,
                    "Alhuda:AdhanForegroundWakeLock"
                )?.apply {
                    setReferenceCounted(false)
                    acquire(10 * 60 * 1000L) // 10 minutes max
                }
            } catch (_: Exception) { null }
        } catch (_: Exception) {}

        // 2. Setup Persistent Notification Channel (Silent & Low Priority)
        createNotificationChannel()

        // 3. Build & show Persistent Adhan Notification (ID 8888) with non-dismissible flags & deleteIntent
        val notification = buildActiveAdhanNotification(this, prayerName)

        // 5. Start Foreground immediately using the Persistent Notification (ID 8888)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (e: Exception) {
            startForeground(NOTIFICATION_ID, notification)
        }

        // 6. Apply alarm stream volume cleanly BEFORE registering volume receiver or starting playback
        val playerVol = applyAlarmStreamVolume(volume)

        // 7. Request Audio Focus so OS routes lock screen hardware keys to this alarm
        requestAudioFocus()

        // 8. Initialize Native MediaPlayer on ALARM stream
        try {
            val resourceId = getRawResourceId(rawRes, soundId)
            val afd = resources.openRawResourceFd(resourceId)
            assetFileDescriptor = afd
            mediaPlayer = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
                setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)

                setVolume(playerVol, playerVol)

                setOnCompletionListener {
                    handleStop()
                    stopSelf()
                }
                setOnErrorListener { _, _, _ ->
                    handleStop()
                    stopSelf()
                    true
                }
                prepare()
                start()
            }
            playbackStartTime = System.currentTimeMillis()
            lastStartTimeMillis = playbackStartTime
        } catch (e: Exception) {
            handleStop()
            stopSelf()
            return
        }

        // 9. Setup local MediaSession for lock screen media/headset controls (without setPlaybackToRemote)
        setupMediaSession()

        // 10. Register Hardware Volume Broadcast Receiver (silences adhan when volume buttons pressed)
        registerVolumeReceiver()
    }

    private fun applyAlarmStreamVolume(volumePercent: Double): Float {
        try {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            if (audioManager != null && previousAlarmVolume == null) {
                previousAlarmVolume = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
            }
        } catch (_: Exception) {}
        return AdhanVolumeManager.applyAlarmStreamTarget(this, volumePercent) {
            lastInternalVolumeChangeTime = System.currentTimeMillis()
        }
    }

    private fun restoreAlarmStreamVolume() {
        try {
            val prev = previousAlarmVolume ?: return
            previousAlarmVolume = null
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
            lastInternalVolumeChangeTime = System.currentTimeMillis()
            audioManager.setStreamVolume(AudioManager.STREAM_ALARM, prev, 0)
        } catch (_: Exception) {}
    }

    private fun setupMediaSession() {
        if (mediaSession != null) return
        try {
            val session = MediaSession(applicationContext, "AlhudaAdhanSession")
            mediaSession = session

            val playbackState = PlaybackState.Builder()
                .setState(PlaybackState.STATE_PLAYING, PlaybackState.PLAYBACK_POSITION_UNKNOWN, 1.0f)
                .setActions(
                    PlaybackState.ACTION_STOP or
                    PlaybackState.ACTION_PAUSE or
                    PlaybackState.ACTION_PLAY_PAUSE
                )
                .build()
            session.setPlaybackState(playbackState)

            session.setCallback(object : MediaSession.Callback() {
                override fun onStop() {
                    if (isPlaying) {
                        Log.i("AdhanForegroundService", "MediaSession onStop received. Stopping Adhan.")
                        handleStop()
                        stopSelf()
                    }
                }

                override fun onPause() {
                    if (isPlaying) {
                        Log.i("AdhanForegroundService", "MediaSession onPause received. Stopping Adhan.")
                        handleStop()
                        stopSelf()
                    }
                }

                override fun onMediaButtonEvent(mediaButtonIntent: Intent): Boolean {
                    val keyEvent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        mediaButtonIntent.getParcelableExtra(Intent.EXTRA_KEY_EVENT, KeyEvent::class.java)
                    } else {
                        @Suppress("DEPRECATION")
                        mediaButtonIntent.getParcelableExtra(Intent.EXTRA_KEY_EVENT)
                    }
                    if (keyEvent?.action == KeyEvent.ACTION_DOWN) {
                        when (keyEvent.keyCode) {
                            KeyEvent.KEYCODE_VOLUME_UP,
                            KeyEvent.KEYCODE_VOLUME_DOWN,
                            KeyEvent.KEYCODE_VOLUME_MUTE,
                            KeyEvent.KEYCODE_HEADSETHOOK,
                            KeyEvent.KEYCODE_MEDIA_STOP,
                            KeyEvent.KEYCODE_MEDIA_PAUSE,
                            KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE -> {
                                Log.i("AdhanForegroundService", "Media button key event (${keyEvent.keyCode}). Stopping Adhan.")
                                handleStop()
                                stopSelf()
                                return true
                            }
                        }
                    }
                    return super.onMediaButtonEvent(mediaButtonIntent)
                }
            })

            session.isActive = true
        } catch (e: Exception) {
            Log.e("AdhanForegroundService", "Error setting up MediaSession: $e")
        }
    }

    private fun releaseMediaSession() {
        if (mediaSession != null) {
            try {
                mediaSession?.isActive = false
                mediaSession?.release()
            } catch (_: Exception) {}
            mediaSession = null
        }
    }

    private fun registerVolumeReceiver() {
        if (volumeReceiver != null) return
        try {
            volumeReceiver = object : BroadcastReceiver() {
                override fun onReceive(context: Context?, intent: Intent?) {
                    val action = intent?.action
                    if (action != "android.media.VOLUME_CHANGED_ACTION") return

                    val now = System.currentTimeMillis()
                    // 3000ms initial guard to ignore audio initialization / focus routing broadcasts
                    if (playbackStartTime > 0L && now - playbackStartTime < 3000L) {
                        return
                    }
                    // 1500ms guard after internal alarm volume adjustment
                    if (lastInternalVolumeChangeTime > 0L && now - lastInternalVolumeChangeTime < 1500L) {
                        return
                    }

                    if (!isPlaying) return

                    val streamType = intent.getIntExtra("android.media.EXTRA_VOLUME_STREAM_TYPE", -1)
                    if (streamType != AudioManager.STREAM_ALARM &&
                        streamType != AudioManager.STREAM_MUSIC &&
                        streamType != AudioManager.STREAM_RING) {
                        return
                    }

                    val newVol = intent.getIntExtra("android.media.EXTRA_VOLUME_STREAM_VALUE", -1)
                    val prevVol = intent.getIntExtra("android.media.EXTRA_PREV_VOLUME_STREAM_VALUE", -1)
                    if (newVol < 0 || prevVol < 0 || newVol == prevVol) return

                    Log.i("AdhanForegroundService", "Hardware volume broadcast received (stream=$streamType, $prevVol -> $newVol). Stopping Adhan.")
                    handleStop()
                    stopSelf()
                }
            }
            val filter = IntentFilter("android.media.VOLUME_CHANGED_ACTION")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(volumeReceiver, filter, Context.RECEIVER_EXPORTED)
            } else {
                registerReceiver(volumeReceiver, filter)
            }
        } catch (e: Exception) {
            Log.e("AdhanForegroundService", "Error registering volume broadcast receiver: $e")
        }
    }

    private fun unregisterVolumeReceiver() {
        if (volumeReceiver != null) {
            try {
                unregisterReceiver(volumeReceiver)
            } catch (_: Exception) {}
            volumeReceiver = null
        }
    }

    private fun requestAudioFocus(): Boolean {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return false
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val playbackAttributes = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                val focusRequest = android.media.AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(playbackAttributes)
                    .setAcceptsDelayedFocusGain(false)
                    .build()
                audioFocusRequest = focusRequest
                audioManager.requestAudioFocus(focusRequest) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
            } else {
                @Suppress("DEPRECATION")
                audioManager.requestAudioFocus(
                    null,
                    AudioManager.STREAM_ALARM,
                    AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
                ) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun abandonAudioFocus() {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                (audioFocusRequest as? android.media.AudioFocusRequest)?.let {
                    audioManager.abandonAudioFocusRequest(it)
                }
                audioFocusRequest = null
            } else {
                @Suppress("DEPRECATION")
                audioManager.abandonAudioFocus(null)
            }
        } catch (_: Exception) {}
    }

    private fun handleStop() {
        if (isStopped && !isPlaying && mediaPlayer == null) return
        isStopped = true
        isPlaying = false
        activeServiceInstance = null

        // 1. Release MediaSession immediately
        releaseMediaSession()

        // 2. Unregister volume receiver immediately BEFORE restoring alarm volume
        unregisterVolumeReceiver()

        // 3. Restore previous system alarm volume and abandon audio focus
        restoreAlarmStreamVolume()
        abandonAudioFocus()

        // Release AssetFileDescriptor
        try {
            assetFileDescriptor?.close()
        } catch (_: Exception) {}
        assetFileDescriptor = null

        // Stop and release MediaPlayer
        if (mediaPlayer != null) {
            try {
                if (mediaPlayer?.isPlaying == true) {
                    mediaPlayer?.stop()
                }
                mediaPlayer?.release()
            } catch (_: Exception) {}
            mediaPlayer = null
        }

        // Release WakeLocks safely
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {}
        wakeLock = null

        // Check if persistent notification is enabled
        val isPersistentEnabled = try {
            val prefs = getSharedPreferences("dev.glitch.alhuda.alarm_prefs", Context.MODE_PRIVATE)
            prefs.getBoolean("is_persistent_notification_enabled", true)
        } catch (_: Exception) { true }

        // Stop foreground: If persistent notification is enabled, detach it so ID 8888 remains
        // and transitions back smoothly to the upcoming prayer countdown without disappearing or duplicating.
        // If disabled, remove it immediately.
        try {
            if (isPersistentEnabled) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    stopForeground(STOP_FOREGROUND_DETACH)
                } else {
                    @Suppress("DEPRECATION")
                    stopForeground(false)
                }
            } else {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                } else {
                    @Suppress("DEPRECATION")
                    stopForeground(true)
                }
            }
        } catch (_: Exception) {}

        // If persistent notification is enabled, update ID 8888 natively to the upcoming prayer immediately
        if (isPersistentEnabled) {
            refreshPersistentNotificationToNextPrayer(this)
        }

        // Broadcast to close AdhanAlarmActivity if visible
        try {
            val stopBroadcast = Intent(BROADCAST_ADHAN_STOPPED).apply {
                setPackage(packageName)
            }
            sendBroadcast(stopBroadcast)
        } catch (_: Exception) {}

        // Notify Flutter engine/channel so UI updates and persistent notification refreshes once
        AdhanVolumeManager.notifyFlutterToStop()
        AdhanPlugin.notifyFlutterToStop()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            // Ensure any legacy or high-priority adhan channels are deleted
            try {
                nm?.deleteNotificationChannel("adhan_alarm_high_priority_v1")
                nm?.deleteNotificationChannel("adhan_alarm_channel_v9")
                nm?.deleteNotificationChannel("adhan_control_channel_v7")
            } catch (_: Exception) {}

            // Ensure persistent channel exists
            if (nm?.getNotificationChannel(PERSISTENT_CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    PERSISTENT_CHANNEL_ID,
                    "إشعار مواقيت الصلاة الدائم",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "عرض الصلاة القادمة والوقت المتبقي بشكل دائم في الإشعارات"
                    setSound(null, null)
                    enableVibration(false)
                    lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
                }
                nm?.createNotificationChannel(channel)
            }

            // Ensure high-priority silent channel for active Adhan exists (visible on lock screen)
            if (nm?.getNotificationChannel(ACTIVE_ADHAN_CHANNEL_ID) == null) {
                val activeChannel = NotificationChannel(
                    ACTIVE_ADHAN_CHANNEL_ID,
                    "تنبيه الأذان النشط",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "إظهار إشعار الأذان وزر الإيقاف بوضوح أثناء الأذان وعلى شاشة القفل"
                    setSound(null, null)
                    enableVibration(true)
                    lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
                }
                nm?.createNotificationChannel(activeChannel)
            }
        }
    }

    private fun getRawResourceId(rawResName: String?, soundId: String?): Int {
        if (!rawResName.isNullOrEmpty()) {
            val id = resources.getIdentifier(rawResName, "raw", packageName)
            if (id != 0) return id
        }

        val soundIdMap = mapOf(
            "rifaat" to "mohamed_rifaat",
            "mostafa_ismail" to "mostafa_ismail",
            "abdulbasit" to "abdulbasit_abdulsamad",
            "minshawi" to "mohamed_siddiq_elminshawi",
            "shuaisha" to "abul_aynayn_shuaisha",
            "hussary" to "mahmoud_khalil_alhussary",
            "mahmoud_ramadan" to "mahmoud_mohamed_ramadan",
            "banna" to "mohamed_ali_elbanna",
            "qatami" to "nasser_al_qatami",
            "makkah" to "makkah_ali_mullah",
            "madinah" to "madinah",
            "alafasy" to "mishary_alafasy",
            "basnawi" to "ahmed_basnawi",
            "essam_khan" to "essam_khan",
            "ahmad_khoja" to "ahmad_khoja",
            "dubai" to "dubai"
        )

        val resName = soundIdMap[soundId] ?: soundId ?: "nasser_al_qatami"
        val id = resources.getIdentifier(resName, "raw", packageName)
        return if (id != 0) id else R.raw.nasser_al_qatami
    }

    override fun onDestroy() {
        handleStop()
        super.onDestroy()
    }
}
