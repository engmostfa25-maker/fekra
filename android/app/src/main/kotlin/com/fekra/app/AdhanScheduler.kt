package com.fekra.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import androidx.core.app.NotificationManagerCompat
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
    private const val KEY_ARMED = "armedCount"
    private const val KEY_NEXT_AT = "nextAt"
    private const val KEY_LAST_ERROR = "lastError"
    private const val KEY_LAST_NOTIFIED_AT = "lastNotifiedAt"
    private const val KEY_LAST_NOTIFIED_NAME = "lastNotifiedName"
    private const val KEY_LAST_PLAY_MODE = "lastPlayMode"
    const val ACTION_FIRE = "com.fekra.app.ADHAN_FIRE"
    const val ACTION_OPEN = "com.fekra.app.ADHAN_OPEN"

    /** أقصى عدد منبهات بنحتفظ بيهم (٥ صلوات × ٣٠ يوم). */
    private const val MAX_ALARMS = 150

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

    /** بيسجّل فشل حصل على الجهاز عشان يبان في كارت حالة الأذان. */
    /**
     * بيتسجل لما إشعار الأذان يتنشر فعلاً من الـreceiver: ده الدليل الوحيد
     * اللي بيثبت إن المنبه ضرب والتطبيق مقفول، وبيتقري في شاشة التشخيص.
     */
    fun noteNotified(context: Context, name: String) {
        prefs(context).edit()
            .putLong(KEY_LAST_NOTIFIED_AT, System.currentTimeMillis())
            .putString(KEY_LAST_NOTIFIED_NAME, name)
            .apply()
    }

    fun noteError(context: Context, message: String) {
        prefs(context).edit().putString(KEY_LAST_ERROR, message).apply()
    }

    /**
     * الطريقة اللي صوت الأذان اشتغل بيها آخر مرة: خدمة الأذان الأمامية، أو
     * التشغيل جوه عملية التطبيق لما النظام يرفض الخدمة. السجل ده هو اللي
     * بيثبت في شاشة التشخيص إن الإشعار جه ومعاه صوت، ولا جه لوحده.
     */
    fun notePlayback(context: Context, mode: String) {
        prefs(context).edit().putString(KEY_LAST_PLAY_MODE, mode).apply()
    }

    fun setRespectSilent(context: Context, respect: Boolean) {
        prefs(context).edit().putBoolean(KEY_RESPECT_SILENT, respect).apply()
    }

    fun respectSilent(context: Context): Boolean = prefs(context).getBoolean(KEY_RESPECT_SILENT, false)

    /** أندرويد ١٢+: من غير الإذن ده مفيش منبهات دقيقة خالص. */
    fun canScheduleExact(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return false
        return manager.canScheduleExactAlarms()
    }

    private fun immutable(): Int {
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return flags
    }

    private fun fireIntent(context: Context, requestCode: Int, entry: Entry?): PendingIntent {
        val intent = Intent(context, AdhanAlarmReceiver::class.java).apply {
            action = ACTION_FIRE
            if (entry != null) {
                putExtra("key", entry.key)
                putExtra("name", entry.name)
            }
        }
        return PendingIntent.getBroadcast(context, requestCode, intent, immutable())
    }

    /**
     * شاشة المنبه اللي بتظهر في شريط الحالة. لازم تكون PendingIntent لنشاط،
     * مش broadcast، وإلا setAlarmClock بيرمي استثناء والمنبه مبيتظبطش خالص.
     */
    private fun showIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_OPEN
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        return PendingIntent.getActivity(context, 9001, intent, immutable())
    }

    /** يرجّع عدد المنبهات اللي اتظبطت فعلاً. بيستخدمه البوت كمان. */
    fun armAll(context: Context): Int {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return 0
        val now = System.currentTimeMillis()
        val upcoming = load(context).filter { it.at > now + 2000L }.sortedBy { it.at }.take(MAX_ALARMS)
        val show = showIntent(context)
        var armed = 0
        var lastError: String? = null

        for (i in 0 until MAX_ALARMS) {
            val entry = upcoming.getOrNull(i)
            val pi = fireIntent(context, i, entry)
            if (entry == null) {
                try {
                    manager.cancel(pi)
                } catch (_: Exception) {
                }
                continue
            }
            var done = false
            try {
                manager.setAlarmClock(AlarmManager.AlarmClockInfo(entry.at, show), pi)
                done = true
            } catch (e: Exception) {
                lastError = "setAlarmClock: ${e.javaClass.simpleName}"
            }
            if (!done) {
                try {
                    manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, entry.at, pi)
                    done = true
                } catch (e: Exception) {
                    lastError = "setExactAndAllowWhileIdle: ${e.javaClass.simpleName}"
                }
            }
            if (!done) {
                try {
                    manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, entry.at, pi)
                    done = true
                    lastError = "inexact only: exact alarm permission missing"
                } catch (e: Exception) {
                    lastError = "setAndAllowWhileIdle: ${e.javaClass.simpleName}"
                }
            }
            if (done) armed++
        }

        val nextAt = upcoming.firstOrNull()?.at ?: 0L
        prefs(context).edit()
            .putInt(KEY_ARMED, armed)
            .putLong(KEY_NEXT_AT, nextAt)
            .putString(KEY_LAST_ERROR, lastError)
            .apply()
        return armed
    }

    fun cancelAll(context: Context) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        for (i in 0 until MAX_ALARMS) {
            try {
                manager?.cancel(fireIntent(context, i, null))
            } catch (_: Exception) {
            }
        }
        prefs(context).edit()
            .remove(KEY_PENDING)
            .putInt(KEY_ARMED, 0)
            .putLong(KEY_NEXT_AT, 0L)
            .apply()
    }

    /**
     * حالة الأذان على الجهاز، عشان التطبيق يعرض للمستخدم ليه مبيشتغلش
     * بدل ما يفضل ساكت.
     */
    fun diagnose(context: Context): Map<String, Any?> {
        val p = prefs(context)
        val power = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val batteryIgnored = power?.isIgnoringBatteryOptimizations(context.packageName) ?: true
        return mapOf(
            "canExact" to canScheduleExact(context),
            "notificationsEnabled" to NotificationManagerCompat.from(context).areNotificationsEnabled(),
            "batteryIgnored" to batteryIgnored,
            "armedCount" to p.getInt(KEY_ARMED, 0),
            "nextAlarmAt" to p.getLong(KEY_NEXT_AT, 0L),
            "pendingCount" to load(context).size,
            "lastError" to p.getString(KEY_LAST_ERROR, null),
            "lastNotifiedAt" to p.getLong(KEY_LAST_NOTIFIED_AT, 0L),
            "lastNotifiedName" to p.getString(KEY_LAST_NOTIFIED_NAME, null),
            "lastPlayMode" to p.getString(KEY_LAST_PLAY_MODE, null),
            "respectSilent" to p.getBoolean(KEY_RESPECT_SILENT, false),
            "sdkInt" to Build.VERSION.SDK_INT,
        )
    }
}
