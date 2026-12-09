package com.fekra.app

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

/**
 * المنبه ضرب: بننشر إشعار الأول، وبعدها بنشغّل خدمة الأذان، وبعدها بنرجّع
 * ترتيب المنبهات الجاية.
 *
 * الإشعار الأول مقصود: أندرويد ١٢+ بيمنع تشغيل خدمة من الخلفية في حالات
 * كتير، ولما الخدمة تترفض قبل كده كان المستخدم بياخد ولا حاجة خالص. الإشعار
 * مش محتاج خدمة ولا التطبيق حي، فأسوأ حالة بقت تنبيه عادي بدل صمت.
 */
class AdhanAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val name = intent.getStringExtra("name") ?: "الصلاة"
        val key = intent.getStringExtra("key") ?: "prayer"

        val notified = postAlert(context, name, key)

        val service = Intent(context, AdhanService::class.java).apply {
            action = AdhanService.ACTION_PLAY
            putExtra("key", key)
            putExtra("name", name)
        }
        try {
            ContextCompat.startForegroundService(context, service)
        } catch (e: Exception) {
            // الموبايل رفض يشغّل الخدمة من الخلفية: بنسجّل السبب عشان يبان
            // للمستخدم في كارت حالة الأذان بدل ما يفضل ساكت.
            AdhanScheduler.noteError(context, "service start refused: ${e.javaClass.simpleName}")
        }

        if (notified) AdhanScheduler.noteNotified(context, name)

        try {
            AdhanScheduler.armAll(context)
        } catch (_: Exception) {
        }
    }

    /** بينشر تنبيه الأذان من غير أي اعتماد على Flutter أو على خدمة. */
    private fun postAlert(context: Context, name: String, key: String): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) {
                AdhanScheduler.noteError(context, "notify: إذن التنبيهات مقفول")
                return false
            }
        }
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "الأذان",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "أذان الصلاة وقت ما يدخل"
                enableVibration(true)
            }
            manager.createNotificationChannel(channel)
        }

        val open = Intent(context, MainActivity::class.java).apply {
            action = AdhanScheduler.ACTION_OPEN
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) flags = flags or PendingIntent.FLAG_IMMUTABLE
        val content = PendingIntent.getActivity(context, ALERT_ID, open, flags)

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("حان الآن وقت أذان $name")
            .setContentText("اضغط لفتح فكرة")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setAutoCancel(true)
            .setContentIntent(content)
            .build()

        return try {
            NotificationManagerCompat.from(context).notify(ALERT_ID, notification)
            true
        } catch (e: Exception) {
            AdhanScheduler.noteError(context, "notify: ${e.javaClass.simpleName}")
            false
        }
    }

    companion object {
        private const val CHANNEL_ID = "fekra_adhan_alert_v1"
        private const val ALERT_ID = 7311
    }
}
