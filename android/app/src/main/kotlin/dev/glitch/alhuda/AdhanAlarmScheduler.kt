package dev.glitch.alhuda

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject

object AdhanAlarmScheduler {

    private const val TAG = "AdhanAlarmScheduler"
    private const val PREFS_NAME = "dev.glitch.alhuda.alarm_prefs"
    private const val KEY_SCHEDULED_IDS = "scheduled_alarm_ids"
    private const val KEY_SCHEDULE_DATA = "saved_schedule_data"
    private const val KEY_SCHEDULE_TABLE = "saved_schedule_table"
    private const val KEY_HIJRI_DATE = "saved_hijri_date"
    private const val KEY_DAILY_SCHEDULES = "saved_daily_schedules"

    data class NextPrayerInfo(
        val prayerName: String,
        val triggerAtMillis: Long
    )

    fun scheduleAlarms(
        context: Context,
        alarms: List<Map<String, Any>>,
        scheduleTable: String? = null,
        hijriDate: String? = null,
        dailySchedules: List<Map<String, Any>>? = null
    ) {
        val appContext = context.applicationContext
        val alarmManager = appContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return

        // Cancel previous alarms first to prevent ghost/duplicate alarms
        cancelAllAlarms(appContext)

        val scheduledIds = mutableSetOf<Int>()

        // Save scheduled alarms list, table, date, and 7-day schedule table to SharedPreferences
        try {
            val jsonArray = JSONArray()
            for (map in alarms) {
                val obj = JSONObject()
                for ((k, v) in map) {
                    obj.put(k, v)
                }
                jsonArray.put(obj)
            }
            val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val editor = prefs.edit().putString(KEY_SCHEDULE_DATA, jsonArray.toString())
            if (!scheduleTable.isNullOrEmpty()) {
                editor.putString(KEY_SCHEDULE_TABLE, scheduleTable)
            }
            if (!hijriDate.isNullOrEmpty()) {
                editor.putString(KEY_HIJRI_DATE, hijriDate)
            }
            if (!dailySchedules.isNullOrEmpty()) {
                val dailyArray = JSONArray()
                for (dayMap in dailySchedules) {
                    val obj = JSONObject()
                    for ((k, v) in dayMap) {
                        obj.put(k, v)
                    }
                    dailyArray.put(obj)
                }
                editor.putString(KEY_DAILY_SCHEDULES, dailyArray.toString())
            }
            editor.apply()
        } catch (e: Exception) {
            Log.e(TAG, "Error saving alarms json: $e")
        }

        for (map in alarms) {
            try {
                val id = (map["id"] as? Number)?.toInt() ?: continue
                val type = map["type"] as? String ?: "ADHAN"
                val triggerAtMillis = (map["triggerAtMillis"] as? Number)?.toLong() ?: continue
                val prayerName = map["prayerName"] as? String ?: "الصلاة"
                val soundId = map["soundId"] as? String ?: "qatami"
                val rawRes = map["rawRes"] as? String
                val title = map["title"] as? String
                val muadhin = map["muadhin"] as? String
                val volume = (map["volume"] as? Number)?.toDouble() ?: 1.0
                val isAlarmMode = (map["isAlarmMode"] as? Boolean) ?: true
                val prePrayerMinutes = (map["prePrayerMinutes"] as? Number)?.toInt() ?: 15

                val intent = Intent(appContext, AdhanAlarmReceiver::class.java).apply {
                    action = when (type) {
                        "PRE_PRAYER" -> AdhanAlarmReceiver.ACTION_PRE_PRAYER_ALARM
                        "NOTIFICATION_UPDATE", "NOTIFICATION_SWITCH", "MIDNIGHT_SYNC" ->
                            AdhanAlarmReceiver.ACTION_UPDATE_NOTIFICATION
                        else -> AdhanAlarmReceiver.ACTION_PRAYER_ALARM
                    }
                    putExtra(AdhanAlarmReceiver.EXTRA_ALARM_ID, id)
                    putExtra(AdhanAlarmReceiver.EXTRA_TYPE, type)
                    putExtra(AdhanAlarmReceiver.EXTRA_PRAYER_NAME, prayerName)
                    putExtra(AdhanAlarmReceiver.EXTRA_TRIGGER_AT_MILLIS, triggerAtMillis)
                    putExtra(AdhanAlarmReceiver.EXTRA_SOUND_ID, soundId)
                    putExtra(AdhanAlarmReceiver.EXTRA_RAW_RES, rawRes)
                    putExtra(AdhanAlarmReceiver.EXTRA_TITLE, title)
                    putExtra(AdhanAlarmReceiver.EXTRA_MUADHIN, muadhin)
                    putExtra(AdhanAlarmReceiver.EXTRA_VOLUME, volume)
                    putExtra(AdhanAlarmReceiver.EXTRA_IS_ALARM_MODE, isAlarmMode)
                    putExtra(AdhanAlarmReceiver.EXTRA_PRE_MINUTES, prePrayerMinutes)
                }

                val pendingIntent = PendingIntent.getBroadcast(
                    appContext,
                    id,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )

                val isAudibleAlarm = (type == "ADHAN" || type == "PRE_PRAYER")
                scheduleExact(alarmManager, appContext, id, triggerAtMillis, pendingIntent, isAudibleAlarm)
                scheduledIds.add(id)
            } catch (e: Exception) {
                Log.e(TAG, "Error scheduling alarm: $e")
            }
        }

        saveScheduledAlarmIds(appContext, scheduledIds)
    }

    fun scheduleTestAlarm(
        context: Context,
        delaySeconds: Int,
        prayerName: String,
        soundId: String,
        rawRes: String?,
        title: String?,
        muadhin: String?,
        volume: Double,
        isAlarmMode: Boolean
    ): Boolean {
        val appContext = context.applicationContext
        val alarmManager = appContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return false
        val triggerAtMillis = System.currentTimeMillis() + (delaySeconds * 1000L)
        val id = 9998

        val intent = Intent(appContext, AdhanAlarmReceiver::class.java).apply {
            action = AdhanAlarmReceiver.ACTION_PRAYER_ALARM
            putExtra(AdhanAlarmReceiver.EXTRA_ALARM_ID, id)
            putExtra(AdhanAlarmReceiver.EXTRA_TYPE, "ADHAN")
            putExtra(AdhanAlarmReceiver.EXTRA_PRAYER_NAME, prayerName)
            putExtra(AdhanAlarmReceiver.EXTRA_SOUND_ID, soundId)
            putExtra(AdhanAlarmReceiver.EXTRA_RAW_RES, rawRes)
            putExtra(AdhanAlarmReceiver.EXTRA_TITLE, title)
            putExtra(AdhanAlarmReceiver.EXTRA_MUADHIN, muadhin)
            putExtra(AdhanAlarmReceiver.EXTRA_VOLUME, volume)
            putExtra(AdhanAlarmReceiver.EXTRA_IS_ALARM_MODE, isAlarmMode)
        }

        val pendingIntent = PendingIntent.getBroadcast(
            appContext,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        scheduleExact(alarmManager, appContext, id, triggerAtMillis, pendingIntent)
        return true
    }

    fun scheduleTestPrePrayerAlarm(
        context: Context,
        delaySeconds: Int,
        prayerName: String,
        rawRes: String?,
        volume: Double
    ): Boolean {
        val appContext = context.applicationContext
        val alarmManager = appContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return false
        val triggerAtMillis = System.currentTimeMillis() + (delaySeconds * 1000L)
        val id = 9997

        val intent = Intent(appContext, AdhanAlarmReceiver::class.java).apply {
            action = AdhanAlarmReceiver.ACTION_PRE_PRAYER_ALARM
            putExtra(AdhanAlarmReceiver.EXTRA_ALARM_ID, id)
            putExtra(AdhanAlarmReceiver.EXTRA_TYPE, "PRE_PRAYER")
            putExtra(AdhanAlarmReceiver.EXTRA_PRAYER_NAME, prayerName)
            putExtra(AdhanAlarmReceiver.EXTRA_RAW_RES, rawRes ?: "pre_prayer_dhuhr")
            putExtra(AdhanAlarmReceiver.EXTRA_VOLUME, volume)
        }

        val pendingIntent = PendingIntent.getBroadcast(
            appContext,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        scheduleExact(alarmManager, appContext, id, triggerAtMillis, pendingIntent)
        return true
    }

    private fun scheduleExact(
        alarmManager: AlarmManager,
        context: Context,
        requestCode: Int,
        triggerAtMillis: Long,
        pendingIntent: PendingIntent,
        isAudibleAlarm: Boolean = true
    ) {
        val showIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)?.apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val showPendingIntent = PendingIntent.getActivity(
            context,
            requestCode,
            showIntent ?: Intent(),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        try {
            if (!isAudibleAlarm) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    if (alarmManager.canScheduleExactAlarms()) {
                        alarmManager.setExactAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            triggerAtMillis,
                            pendingIntent
                        )
                    } else {
                        alarmManager.setAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            triggerAtMillis,
                            pendingIntent
                        )
                    }
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent
                    )
                } else {
                    alarmManager.setExact(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent
                    )
                }
                return
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (alarmManager.canScheduleExactAlarms()) {
                    alarmManager.setAlarmClock(
                        AlarmManager.AlarmClockInfo(triggerAtMillis, showPendingIntent),
                        pendingIntent
                    )
                } else {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent
                    )
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(triggerAtMillis, showPendingIntent),
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent
                )
            }
        } catch (e: Exception) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent
                    )
                } else {
                    alarmManager.set(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pendingIntent
                    )
                }
            } catch (e2: Exception) {
                Log.e(TAG, "Failed all exact alarm options: $e2")
            }
        }
    }

    fun cancelAlarm(context: Context, id: Int) {
        val appContext = context.applicationContext
        val alarmManager = appContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(appContext, AdhanAlarmReceiver::class.java)
        val pendingIntent = PendingIntent.getBroadcast(
            appContext,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        } catch (_: Exception) {}

        val scheduledIds = getScheduledAlarmIds(appContext).toMutableSet()
        scheduledIds.remove(id)
        saveScheduledAlarmIds(appContext, scheduledIds)
    }

    fun cancelAllAlarms(context: Context) {
        val appContext = context.applicationContext
        val alarmManager = appContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val scheduledIds = getScheduledAlarmIds(appContext)

        for (id in scheduledIds) {
            val intent = Intent(appContext, AdhanAlarmReceiver::class.java)
            val pendingIntent = PendingIntent.getBroadcast(
                appContext,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            try {
                alarmManager.cancel(pendingIntent)
                pendingIntent.cancel()
            } catch (_: Exception) {}
        }

        saveScheduledAlarmIds(appContext, emptySet())
    }

    fun saveScheduleData(context: Context, json: String) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putString(KEY_SCHEDULE_DATA, json).apply()
    }

    fun loadScheduleData(context: Context): String? {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getString(KEY_SCHEDULE_DATA, null)
    }

    fun getNextPrayer(
        context: Context,
        minAfterMillis: Long = System.currentTimeMillis()
    ): NextPrayerInfo? {
        val appContext = context.applicationContext
        val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val jsonStr = prefs.getString(KEY_SCHEDULE_DATA, null) ?: return null
        val validPrayers = setOf("الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء")
        try {
            val arr = JSONArray(jsonStr)
            var earliestInfo: NextPrayerInfo? = null
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                val type = obj.optString("type", "")
                val name = obj.optString("prayerName", "")
                val trigger = obj.optLong("triggerAtMillis", 0L)
                // Only actual prayer times (ADHAN or NOTIFICATION_UPDATE), never NOTIFICATION_SWITCH / MIDNIGHT_SYNC
                if ((type == "ADHAN" || type == "NOTIFICATION_UPDATE") && name in validPrayers) {
                    if (trigger > minAfterMillis) {
                        if (earliestInfo == null || trigger < earliestInfo.triggerAtMillis) {
                            earliestInfo = NextPrayerInfo(name, trigger)
                        }
                    }
                }
            }
            return earliestInfo
        } catch (e: Exception) {
            Log.e(TAG, "Error getting next prayer: $e")
            return null
        }
    }

    fun buildPersistentBody(
        context: Context,
        referenceTimeMillis: Long,
        activePrayerName: String?
    ): Pair<String, String> {
        val appContext = context.applicationContext
        val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val dailyJson = prefs.getString(KEY_DAILY_SCHEDULES, null)

        if (!dailyJson.isNullOrEmpty()) {
            try {
                val sdf = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US)
                val targetDateKey = sdf.format(java.util.Date(referenceTimeMillis))
                val arr = JSONArray(dailyJson)
                var matchedObj: JSONObject? = null
                var fallbackObj: JSONObject? = null
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    if (fallbackObj == null) fallbackObj = obj
                    if (obj.optString("dateKey", "") == targetDateKey) {
                        matchedObj = obj
                        break
                    }
                }
                val dayObj = matchedObj ?: fallbackObj
                if (dayObj != null) {
                    val hijri = dayObj.optString("hijriDate", "")
                    val header = if (hijri.isNotEmpty()) "📅 $hijri" else "تطبيق الهُدى - مواقيت الصلاة"
                    fun pMark(name: String): String = if (name == activePrayerName) "◀ " else "   "
                    val f = dayObj.optString("fajr", "")
                    val s = dayObj.optString("sunrise", "")
                    val d = dayObj.optString("dhuhr", "")
                    val a = dayObj.optString("asr", "")
                    val m = dayObj.optString("maghrib", "")
                    val isha = dayObj.optString("isha", "")
                    val table = listOf(
                        "${pMark("الفجر")}الفجر: $f  •  ${pMark("الشروق")}الشروق: $s",
                        "${pMark("الظهر")}الظهر: $d  •  ${pMark("العصر")}العصر: $a",
                        "${pMark("المغرب")}المغرب: $m  •  ${pMark("العشاء")}العشاء: $isha"
                    ).joinToString("\n")
                    return Pair(header, "$header\n\n$table")
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error building persistent body from daily schedules: $e")
            }
        }

        val savedTable = getSavedScheduleTable(appContext)
        val savedHijri = getSavedHijriDate(appContext)
        val header = if (!savedHijri.isNullOrEmpty()) "📅 $savedHijri" else "تطبيق الهُدى - مواقيت الصلاة"
        val bigText = if (!savedTable.isNullOrEmpty()) "$header\n\n$savedTable" else header
        return Pair(header, bigText)
    }

    fun getSavedScheduleTable(context: Context): String? {
        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getString(KEY_SCHEDULE_TABLE, null)
    }

    fun getSavedHijriDate(context: Context): String? {
        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getString(KEY_HIJRI_DATE, null)
    }

    fun formatPrayerTime(millis: Long): String {
        val cal = java.util.Calendar.getInstance().apply { timeInMillis = millis }
        val hour = cal.get(java.util.Calendar.HOUR_OF_DAY)
        val minute = String.format(java.util.Locale.US, "%02d", cal.get(java.util.Calendar.MINUTE))
        val period = if (hour >= 12) "م" else "ص"
        val displayHour = when {
            hour == 0 -> 12
            hour > 12 -> hour - 12
            else -> hour
        }
        val hourStr = String.format(java.util.Locale.US, "%02d", displayHour)
        return "$hourStr:$minute $period"
    }

    private fun getScheduledAlarmIds(context: Context): Set<Int> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val set = prefs.getStringSet(KEY_SCHEDULED_IDS, emptySet()) ?: emptySet()
        return set.mapNotNull { it.toIntOrNull() }.toSet()
    }

    private fun saveScheduledAlarmIds(context: Context, ids: Set<Int>) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putStringSet(KEY_SCHEDULED_IDS, ids.map { it.toString() }.toSet()).apply()
    }
}
