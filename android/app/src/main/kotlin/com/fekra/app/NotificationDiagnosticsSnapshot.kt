package com.fekra.app

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

/**
 * حالة التنبيهات على الجهاز زي ما النظام شايفها دلوقتي.
 *
 * كل حاجة هنا بتتقري من النظام وقت الطلب: إذن التنبيهات، المنبهات الدقيقة،
 * البطارية، والقنوات وصوتها. الغرض إن شاشة التشخيص تقول الحقيقة بدل التخمين.
 */
object NotificationDiagnosticsSnapshot {

    /**
     * [expectsSound] = القناة دي المفروض يبقى ليها صوت. القناة الصامتة اللي
     * المفروض صوتها شغال هي عطل، مش علامة خضرا.
     */
    private data class ChannelSpec(val id: String, val label: String, val expectsSound: Boolean = false)

    // نفس الأيديوم اللي التنبيهات بتستخدمها فعلاً في الكود.
    private val CHANNELS = listOf(
        ChannelSpec("fekra_alerts_signature", "تنبيهات فكرة"),
        ChannelSpec("fekra_prayer_signature", "مواقيت الصلاة"),
        ChannelSpec("fekra_daily_brief_v1", "موجز فكرة اليومي"),
        ChannelSpec("fekra_adhan_alert_v2", "الأذان (التنبيه)", expectsSound = true),
        ChannelSpec("fekra_adhan_playing_v1", "الأذان شغال"),
    )

    // -1 هي علامة «القناة مش موجودة» اللي بنحطها فوق. أي قيمة تانية غريبة
    // بتتعرض برقمها، ومينفعش تتقال عليها «لسه مش موجودة» وهي موجودة.
    private fun importanceLabel(importance: Int): String = when (importance) {
        -1, NotificationManager.IMPORTANCE_UNSPECIFIED -> "لسه مش موجودة"
        NotificationManager.IMPORTANCE_NONE -> "مقفولة"
        NotificationManager.IMPORTANCE_MIN -> "صامتة تماماً"
        NotificationManager.IMPORTANCE_LOW -> "من غير صوت"
        NotificationManager.IMPORTANCE_DEFAULT -> "عادية"
        NotificationManager.IMPORTANCE_HIGH -> "عالية"
        // Importance.max في flutter_local_notifications بيتبعت 5.
        NotificationManager.IMPORTANCE_MAX -> "عالية (أقصى)"
        else -> "أهمية $importance"
    }

    fun snapshot(context: Context): Map<String, Any?> {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager

        val permissionGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }

        val channels = ArrayList<Map<String, Any?>>()
        for (spec in CHANNELS) {
            val channel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                nm?.getNotificationChannel(spec.id)
            } else {
                null
            }
            val importance = channel?.importance ?: -1
            channels.add(
                mapOf(
                    "id" to spec.id,
                    "label" to spec.label,
                    "exists" to (channel != null),
                    "importance" to importance,
                    "importanceLabel" to importanceLabel(importance),
                    "hasSound" to (channel?.sound != null),
                    "expectsSound" to spec.expectsSound,
                    "vibrates" to (channel?.shouldVibrate() ?: false),
                ),
            )
        }

        val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                am?.canScheduleExactAlarms() ?: false
            } catch (e: Exception) {
                false
            }
        } else {
            true
        }

        val batteryIgnored = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                pm?.isIgnoringBatteryOptimizations(context.packageName) ?: true
            } catch (e: Exception) {
                true
            }
        } else {
            true
        }

        val deviceIdle = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                pm?.isDeviceIdleMode ?: false
            } catch (e: Exception) {
                false
            }
        } else {
            false
        }

        val nextSystemAlarm = try {
            am?.nextAlarmClock?.triggerTime ?: 0L
        } catch (e: Exception) {
            0L
        }

        // أندرويد ١٤+ محتاج إذن صريح للشاشة الكاملة، وممكن يترفض.
        val fullScreenAllowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            try {
                nm?.canUseFullScreenIntent() ?: false
            } catch (e: Exception) {
                false
            }
        } else {
            true
        }

        val adhan = AdhanScheduler.diagnose(context)

        return mapOf(
            "permissionGranted" to permissionGranted,
            "notificationsEnabled" to NotificationManagerCompat.from(context).areNotificationsEnabled(),
            "canExact" to canExact,
            "batteryIgnored" to batteryIgnored,
            "powerSaveMode" to (pm?.isPowerSaveMode ?: false),
            "deviceIdle" to deviceIdle,
            "nextSystemAlarmAt" to nextSystemAlarm,
            "fullScreenAllowed" to fullScreenAllowed,
            "channels" to channels,
            "sdkInt" to Build.VERSION.SDK_INT,
            "targetSdk" to context.applicationInfo.targetSdkVersion,
            "device" to "${Build.MANUFACTURER} ${Build.MODEL} (${Build.VERSION.RELEASE})",
            "armedCount" to adhan["armedCount"],
            "pendingCount" to adhan["pendingCount"],
            "nextAlarmAt" to adhan["nextAlarmAt"],
            "lastError" to adhan["lastError"],
            "lastNotifiedAt" to adhan["lastNotifiedAt"],
            "lastNotifiedName" to adhan["lastNotifiedName"],
            "lastPlayMode" to adhan["lastPlayMode"],
        )
    }
}
