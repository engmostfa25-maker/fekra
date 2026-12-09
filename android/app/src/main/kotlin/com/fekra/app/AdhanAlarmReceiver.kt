package com.fekra.app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.os.Build
import android.os.Handler
import android.os.Looper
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
 *
 * وده اللي حصل فعلاً على موبايل حقيقي: الإشعار وصل من غير صوت، لأن المنبه
 * كان غير دقيق (إذن المنبهات الدقيقة مقفول) والنظام رفض الخدمة. عشان كده
 * بقى فيه مسار تاني: لو الخدمة اترفضت، أو مااشتغلتش في أول ثانيتين، الأذان
 * بيتشغّل جوه عملية التطبيق نفسها من غير خدمة (شوف AdhanPlayer).
 */
class AdhanAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // زرار «وقف الأذان» في إشعار التشغيل اللي من غير خدمة.
        if (intent.action == AdhanPlayer.ACTION_STOP) {
            AdhanPlayer.stop()
            try {
                context.startService(Intent(context, AdhanService::class.java).apply {
                    action = AdhanService.ACTION_STOP
                })
            } catch (_: Exception) {
            }
            return
        }

        val name = intent.getStringExtra("name") ?: "الصلاة"
        val key = intent.getStringExtra("key") ?: "prayer"

        val notified = postAlert(context, name, key)

        // لو التنبيه اتنشر، الصوت جاي من قناته هو. مش بنشغّل خدمة ولا مشغّل
        // تاني، عشان الأذان ما يتسمعش مرتين. الخدمة بقت مسار احتياطي بس،
        // لما التنبيه نفسه يترفض (زي إذن التنبيهات المقفول).
        if (notified) {
            AdhanScheduler.notePlayback(context, "notification")
            AdhanScheduler.noteNotified(context, name)
        } else {
            val service = Intent(context, AdhanService::class.java).apply {
                action = AdhanService.ACTION_PLAY
                putExtra("key", key)
                putExtra("name", name)
            }
            var serviceStarted = false
            try {
                ContextCompat.startForegroundService(context, service)
                serviceStarted = true
            } catch (e: Exception) {
                // الموبايل رفض يشغّل الخدمة من الخلفية: بنسجّل السبب عشان يبان
                // للمستخدم في كارت حالة الأذان بدل ما يفضل ساكت.
                AdhanScheduler.noteError(context, "service start refused: ${e.javaClass.simpleName}")
            }
            if (serviceStarted) {
                // الخدمة اتبدأت، بس ده مش دليل إن الصوت طلع. بنتأكد بعد شوية
                // ونشغّل من التطبيق نفسه لو مفيش حاجة شغالة.
                verifyPlaybackSoon(context.applicationContext, name)
            } else {
                playInProcess(context.applicationContext, name, "in-process")
            }
        }

        try {
            AdhanScheduler.armAll(context)
        } catch (_: Exception) {
        }
    }

    /** بعد ما الخدمة تبدأ، بنتأكد إن فيه صوت فعلاً. لو لأ، بنشغّله هنا. */
    private fun verifyPlaybackSoon(context: Context, name: String) {
        try {
            Handler(Looper.getMainLooper()).postDelayed({
                if (AdhanService.isPlaying || AdhanPlayer.isPlaying) {
                    AdhanScheduler.notePlayback(context, "service")
                } else {
                    playInProcess(context, name, "in-process-after-service")
                }
            }, 2500L)
        } catch (_: Exception) {
        }
    }

    private fun playInProcess(context: Context, name: String, mode: String) {
        val ok = AdhanPlayer.start(context, name)
        AdhanScheduler.notePlayback(context, if (ok) mode else "in-process-failed")
    }

    /**
     * بينشر تنبيه الأذان من غير أي اعتماد على Flutter أو على خدمة.
     *
     * الصوت بقى على القناة: صوت الأذان مربوط بيها بسمات صوت «منبه»، فبيتسمع
     * على مسار المنبه ومش بيتقفل لما النغمات أو الميديا تبقى واطية. كده
     * الأذان مش محتاج خدمة تشتغل في الخلفية عشان يتسمع.
     */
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
        val soundUri = AdhanSound.uri(context)
        if (soundUri == null) {
            AdhanScheduler.noteError(context, "adhan sound file cannot be opened")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                manager.deleteNotificationChannel(OLD_CHANNEL_ID)
            } catch (_: Exception) {
            }
            val channel = NotificationChannel(
                CHANNEL_ID,
                "الأذان",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "أذان الصلاة وقت ما يدخل"
                enableVibration(true)
                if (soundUri != null) {
                    setSound(
                        soundUri,
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build(),
                    )
                }
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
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
        val stop = Intent(context, AdhanAlarmReceiver::class.java).apply {
            action = AdhanPlayer.ACTION_STOP
        }
        val stopPi = PendingIntent.getBroadcast(context, ALERT_ID + 1, stop, flags)

        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("حان الآن وقت أذان $name")
            .setContentText("اضغط لفتح فكرة")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(content)
            .addAction(0, "وقف الأذان", stopPi)
        if (soundUri == null) {
            builder.setSilent(true)
        }
        val fullScreen = Intent(context, MainActivity::class.java).apply {
            action = AdhanScheduler.ACTION_OPEN
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val fullPi = PendingIntent.getActivity(context, ALERT_ID + 2, fullScreen, flags)
        builder.setFullScreenIntent(fullPi, true)

        return try {
            NotificationManagerCompat.from(context).notify(ALERT_ID, builder.build())
            true
        } catch (e: Exception) {
            AdhanScheduler.noteError(context, "notify: ${e.javaClass.simpleName}")
            false
        }
    }

    companion object {
        // قناة جديدة بصوت الأذان مربوط بيها. صوت القناة بيتحدد مرة واحدة
        // وقت الإنشاء ومينفعش يتغيّر بعد كده، عشان كده القناة القديمة
        // الصامتة بتتشال ودي بتحل مكانها.
        private const val CHANNEL_ID = "fekra_adhan_alert_v2"
        private const val OLD_CHANNEL_ID = "fekra_adhan_alert_v1"
        private const val ALERT_ID = 7311
    }
}
