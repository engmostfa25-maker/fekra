package com.fekra.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/**
 * أذان الصلاة: بنخزّن مواعيد الصلوات الجاية على الجهاز، وبنظبط لكل واحد
 * «منبه» دقيق في AlarmManager. التخزين على الجهاز مهم عشان الموبايل لو اترستّر
 * نقدر نرجّع المنبهات من غير ما التطبيق يفتح (شوف AdhanBootReceiver).
 */
object AdhanScheduler {
    const val PREFS = "fekra_adhan"
    private const val KEY_PENDING = "pending"
    private const val KEY_RESPECT_SILENT = "respectSilent"
    const val ACTION_FIRE = "com.fekra.app.ADHAN_FIRE"

    /** أقصى عدد منبهات بنحتفظ بيهم (١٠ صلوات × يومين). */
    private const val MAX_ALARMS = 20

    data class Entry(val at: Long, val key: String, val name: String)

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun store(context: Context, entries: List<Entry>) {
        val arr = JSONArray()
        for (e in entries) {
            arr.put(JSONObject().put("at", e.at).put("key", e.key).put("name", e.name))
        }
        prefs(context).edit().putString(KEY_PENDING, arr.toString()).apply()
    }

    fun load(context: Context): List<Entry> {
        val raw = prefs(context).getString(KEY_PENDING, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            val out = ArrayList<Entry>(arr.length())
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                val at = o.optLong("at", 0L)
                if (at > 0L) out.add(Entry(at, o.optString("key"), o.optString("name")))
            }
            out
        } catch (e: Exception) {
            emptyList()
        }
    }

    fun setRespectSilent(context: Context, respect: Boolean) {
        prefs(context).edit().putBoolean(KEY_RESPECT_SILENT, respect).apply()
    }

    fun respectSilent(context: Context): Boolean = prefs(context).getBoolean(KEY_RESPECT_SILENT, false)

    private fun pendingIntent(context: Context, requestCode: Int, entry: Entry?): PendingIntent {
        val intent = Intent(context, AdhanAlarmReceiver::class.java).apply {
            action = ACTION_FIRE
            if (entry != null) {
                putExtra("key", entry.key)
                putExtra("name", entry.name)
            }
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    /** يرجّع كل المنبهات اللي لسه جاية. بيستخدمه البوت كمان. */
    fun armAll(context: Context) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val now = System.currentTimeMillis()
        val upcoming = load(context).filter { it.at > now + 2000L }.sortedBy { it.at }.take(MAX_ALARMS)
        for (i in 0 until MAX_ALARMS) {
            val entry = upcoming.getOrNull(i)
            val pi = pendingIntent(context, i, entry)
            if (entry == null) {
                try {
                    manager.cancel(pi)
                } catch (_: Exception) {
                }
                continue
            }
            try {
                // setAlarmClock هو اللي بيسمح ببدء خدمة صوت من الخلفية على أندرويد ١٢+
                // وكمان بيوري المنبه للمستخدم في شريط الحالة.
                manager.setAlarmClock(AlarmManager.AlarmClockInfo(entry.at, pi), pi)
            } catch (e: SecurityException) {
                try {
                    manager.setExact(AlarmManager.RTC_WAKEUP, entry.at, pi)
                } catch (e2: Exception) {
                    try {
                        manager.set(AlarmManager.RTC_WAKEUP, entry.at, pi)
                    } catch (_: Exception) {
                    }
                }
            } catch (_: Exception) {
            }
        }
    }

    fun cancelAll(context: Context) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        for (i in 0 until MAX_ALARMS) {
            try {
                manager?.cancel(pendingIntent(context, i, null))
            } catch (_: Exception) {
            }
        }
        prefs(context).edit().remove(KEY_PENDING).apply()
    }
}
