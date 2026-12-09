package com.fekra.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import java.io.File

/**
 * بديل لتشغيل الأذان لما النظام يرفض تشغيل خدمة الأذان الأمامية.
 *
 * من أندرويد ١٢ النظام بيمنع تشغيل خدمة أمامية من الخلفية، وبيسيب استثناء
 * واحد للمنبهات الدقيقة. لو المنبه طلع غير دقيق (إذن المنبهات الدقيقة مقفول،
 * أو الموبايل ما سمحش بيه) الاستثناء مش ساري، والخدمة بتترفض، وكان المستخدم
 * بياخد إشعار من غير صوت خالص.
 *
 * الكلاس ده بيشغّل نفس ملف الأذان جوه عملية التطبيق نفسها من غير خدمة:
 * MediaPlayer + قفل تشغيل + تركيز الصوت، ومعاهم إشعار فيه زرار «وقف الأذان».
 */
object AdhanPlayer {

    /** الزرار في إشعار التشغيل ده بيرجع للـreceiver نفسه، مش للخدمة. */
    const val ACTION_STOP = "com.fekra.app.ADHAN_STOP_INPROCESS"

    private const val ASSET = "flutter_assets/assets/sounds/adhan.mp3"
    private const val CHANNEL_ID = "fekra_adhan_playing_v1"
    private const val NOTIFICATION_ID = 7712

    @Volatile
    var isPlaying: Boolean = false
        private set

    private var player: MediaPlayer? = null
    private var audioManager: AudioManager? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var appContext: Context? = null

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
            stop()
        }
    }

    /** بيرجّع true لو الصوت اشتغل فعلاً. */
    fun start(context: Context, name: String): Boolean {
        stop()
        appContext = context.applicationContext
        return try {
            val file = assetFile(context)
            val respectSilent = AdhanScheduler.respectSilent(context)
            val usage = if (respectSilent) AudioAttributes.USAGE_MEDIA else AudioAttributes.USAGE_ALARM
            val stream = if (respectSilent) AudioManager.STREAM_MUSIC else AudioManager.STREAM_ALARM
            val attributes = AudioAttributes.Builder()
                .setUsage(usage)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()

            val manager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            audioManager = manager
            if (manager != null) {
                @Suppress("DEPRECATION")
                manager.requestAudioFocus(focusListener, stream, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            }

            // الشاشة مقفولة والموبايل ممكن ينام في نص الأذان: بنقفل الـ CPU.
            try {
                val power = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
                if (power != null) {
                    val lock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "fekra:adhan-inprocess")
                    lock.setReferenceCounted(false)
                    lock.acquire(15 * 60 * 1000L)
                    wakeLock = lock
                }
            } catch (_: Exception) {
            }

            val mp = MediaPlayer()
            mp.setAudioAttributes(attributes)
            mp.setDataSource(file.absolutePath)
            mp.setOnCompletionListener { stop() }
            mp.setOnErrorListener { _, _, _ ->
                AdhanScheduler.noteError(context, "playAdhanInProcess: MediaPlayer error")
                stop()
                true
            }
            mp.prepare()
            mp.start()
            player = mp
            isPlaying = true
            postStopNotification(context, name)
            true
        } catch (e: Exception) {
            AdhanScheduler.noteError(context, "playAdhanInProcess: ${e.javaClass.simpleName}")
            stop()
            false
        }
    }

    fun stop() {
        isPlaying = false
        try {
            player?.stop()
        } catch (_: Exception) {
        }
        try {
            player?.release()
        } catch (_: Exception) {
        }
        player = null
        try {
            wakeLock?.release()
        } catch (_: Exception) {
        }
        wakeLock = null
        try {
            @Suppress("DEPRECATION")
            audioManager?.abandonAudioFocus(focusListener)
        } catch (_: Exception) {
        }
        audioManager = null
        val context = appContext
        if (context != null) {
            try {
                NotificationManagerCompat.from(context).cancel(NOTIFICATION_ID)
            } catch (_: Exception) {
            }
        }
    }

    private fun assetFile(context: Context): File {
        val target = File(context.cacheDir, "adhan_playback.mp3")
        if (!target.exists() || target.length() < 100_000L) {
            context.assets.open(ASSET).use { input ->
                target.outputStream().use { output -> input.copyTo(output) }
            }
        }
        return target
    }

    private fun postStopNotification(context: Context, name: String) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "الأذان شغال (فكرة)",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "زرار وقف الأذان وقت الصلاة"
                    setSound(null, null)
                    enableVibration(false)
                }
                manager?.createNotificationChannel(channel)
            }
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                flags = flags or PendingIntent.FLAG_IMMUTABLE
            }
            val stopIntent = PendingIntent.getBroadcast(
                context,
                7312,
                Intent(context, AdhanAlarmReceiver::class.java).apply { action = ACTION_STOP },
                flags,
            )
            val openIntent = PendingIntent.getActivity(
                context,
                7313,
                Intent(context, MainActivity::class.java).apply {
                    putExtra("adhan_playing", true)
                    putExtra("adhan_name", name)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                },
                flags,
            )
            val notification = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle("الأذان: $name")
                .setContentText("دوس توقف الأذان")
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setOngoing(true)
                .setAutoCancel(false)
                .setContentIntent(openIntent)
                .addAction(android.R.drawable.ic_media_pause, "وقف الأذان", stopIntent)
                .build()
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, notification)
        } catch (_: Exception) {
        }
    }
}
