package dev.glitch.alhuda

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject

class AdhanBootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == Intent.ACTION_TIME_CHANGED ||
            action == Intent.ACTION_TIMEZONE_CHANGED ||
            action == "android.intent.action.QUICKBOOT_POWERON" ||
            action == "com.htc.intent.action.QUICKBOOT_POWERON"
        ) {
            Log.i("AdhanBootReceiver", "System event ($action). Restoring prayer alarms...")
            try {
                val scheduleData = AdhanAlarmScheduler.loadScheduleData(context)
                if (!scheduleData.isNullOrEmpty()) {
                    val now = System.currentTimeMillis()
                    val arr = JSONArray(scheduleData)
                    val futureAlarms = mutableListOf<Map<String, Any>>()

                    for (i in 0 until arr.length()) {
                        val obj = arr.optJSONObject(i) ?: continue
                        val trigger = obj.optLong("triggerAtMillis", 0L)
                        if (trigger <= now) continue

                        val map = mutableMapOf<String, Any>()
                        val keys = obj.keys()
                        while (keys.hasNext()) {
                            val key = keys.next()
                            val value = obj.opt(key)
                            if (value != null && value !== JSONObject.NULL) {
                                map[key] = value
                            }
                        }
                        futureAlarms.add(map)
                    }

                    if (futureAlarms.isNotEmpty()) {
                        AdhanAlarmScheduler.scheduleAlarms(context, futureAlarms)
                        Log.i("AdhanBootReceiver", "Restored ${futureAlarms.size} future prayer alarms.")
                    }
                }
                AdhanForegroundService.refreshPersistentNotificationToNextPrayer(context)
            } catch (e: Exception) {
                Log.e("AdhanBootReceiver", "Error restoring alarms: $e")
            }
        }
    }
}
