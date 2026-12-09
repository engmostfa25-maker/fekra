package com.fekra.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import java.io.File

/**
 * بيشغّل تسجيل الأذان الكامل جوه خدمة أمامية، عشان الصوت يكمّل والتطبيق مقفول
 * والشاشة مقفولة، ويبان إشعار فيه زرار «وقف الأذان» وشاشة كاملة.
 */
class AdhanService : Service() {

    companion object {
        const val ACTION_PLAY = "com.fekra.app.ADHAN_PLAY"
        const val ACTION_STOP = "com.fekra.app.ADHAN_STOP"
        private const val CHANNEL_ID = "fekra_adhan_playing_v1"
        private const val NOTIFICATION_ID = 7711

        /**
         * ملف الأذان. بدّل الملف ده لو عايز تسجيل تاني، مفيش كود بيتغير.
         * المصدر: «أذان يثلج الصدر - مقام كرد» بصوت المؤذن محمد جازي عبدالله
         * (الأذان الموحد في إربد، الأردن)، مرفوع على SoundCloud بواسطة
         * Mohamed El Menisy: https://soundcloud.com/mohamed-el-menisy/athan-mohamed-gazy-kurd
         * الصفحة محددة الرخصة all-rights-reserved، والتسجيل ده محمي بحقوق
         * ناشره. المستخدم اختار استبدال تسجيل CC0 القديم (اللي فضل في تاريخ
         * الريبو) بالتسجيل ده وهو عارف. لو اترفع التطبيق على متجر، راجع حق
         * استخدام التسجيل قبل النشر.
         */
        private const val ASSET = "flutter_assets/assets/sounds/adhan.mp3"

        @Volatile
        var isPlaying: Boolean = false
    }

    private var player: MediaPlayer? = null
    private var audioManager: AudioManager? = null
    private var wakeLock: PowerManager.WakeLock? = null

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
            stopPlayback()
            stopSelf()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopPlayback()
            stopSelf()
            return START_NOT_STICKY
        }
        val name = intent?.getStringExtra("name") ?: "الصلاة"
        startAsForeground(name)
        playAdhan()
        return START_NOT_STICKY
    }

    private fun startAsForeground(name: String) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "الأذان شغال (فكرة)",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "شاشة وزرار وقف الأذان وقت الصلاة"
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(channel)
        }
        val notification = buildNotification(name)
        // أندرويد 14+ بيرمي استثناء لو نوع الخدمة الأمامية مش مسموح، وكان
        // هيوقّع التطبيق ويخلي الأذان يسكت من غير أثر. بنسجّل السبب وبنحاول
        // تاني من غير النوع، عشان يبان في شاشة التشخيص.
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (e: Exception) {
            AdhanScheduler.noteError(this, "startForeground: ${e.javaClass.simpleName}")
            try {
                startForeground(NOTIFICATION_ID, notification)
            } catch (e2: Exception) {
                AdhanScheduler.noteError(this, "startForeground بدون نوع: ${e2.javaClass.simpleName}")
            }
        }
    }

    private fun flagsForPendingIntent(): Int {
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return flags
    }

    private fun buildNotification(name: String): Notification {
        val open = Intent(this, MainActivity::class.java).apply {
            action = "com.fekra.app.ADHAN_OPEN"
            putExtra("adhan_playing", true)
            putExtra("adhan_name", name)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val openIntent = PendingIntent.getActivity(this, 41, open, flagsForPendingIntent())
        val stop = Intent(this, AdhanService::class.java).apply { action = ACTION_STOP }
        val stopIntent = PendingIntent.getService(this, 42, stop, flagsForPendingIntent())

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        @Suppress("DEPRECATION")
        val stopAction = Notification.Action.Builder(
            android.R.drawable.ic_media_pause,
            "وقف الأذان",
            stopIntent
        ).build()

        return builder
            .setContentTitle("الأذان: $name")
            .setContentText("دوس توقف الأذان")
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setOngoing(true)
            .setAutoCancel(false)
            .setCategory(Notification.CATEGORY_ALARM)
            .setContentIntent(openIntent)
            .setFullScreenIntent(openIntent, true)
            .addAction(stopAction)
            .build()
    }

    /**
     * بننسخ الملف من الـ assets لملف مؤقت، لأن assets ممكن تكون مضغوطة في الـ APK
     * و MediaPlayer مش بيعرف يقراها من جوه على طول.
     */
    private fun assetFile(): File {
        val target = File(cacheDir, "adhan_playback.mp3")
        if (!target.exists() || target.length() < 100_000L) {
            assets.open(ASSET).use { input ->
                target.outputStream().use { output -> input.copyTo(output) }
            }
        }
        return target
    }

    private fun playAdhan() {
        stopPlayback()
        try {
            val file = assetFile()
            val respectSilent = AdhanScheduler.respectSilent(this)
            val usage = if (respectSilent) AudioAttributes.USAGE_MEDIA else AudioAttributes.USAGE_ALARM
            val stream = if (respectSilent) AudioManager.STREAM_MUSIC else AudioManager.STREAM_ALARM
            val attributes = AudioAttributes.Builder()
                .setUsage(usage)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()

            val manager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            audioManager = manager
            @Suppress("DEPRECATION")
            manager.requestAudioFocus(focusListener, stream, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)

            // الشاشة مقفولة والموبايل ممكن ينام في نص الأذان: بنقفل الـ CPU
            // صاحي مدة الأذان، وبنقول للـ MediaPlayer يفضل صاحي معاه.
            try {
                val power = getSystemService(Context.POWER_SERVICE) as PowerManager
                val lock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "fekra:adhan")
                lock.setReferenceCounted(false)
                lock.acquire(15 * 60 * 1000L)
                wakeLock = lock
            } catch (_: Exception) {
            }

            val mp = MediaPlayer()
            try {
                mp.setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            } catch (_: Exception) {
            }
            mp.setAudioAttributes(attributes)
            mp.setDataSource(file.absolutePath)
            mp.setOnCompletionListener {
                stopPlayback()
                stopSelf()
            }
            mp.setOnErrorListener { _, _, _ ->
                stopPlayback()
                stopSelf()
                true
            }
            mp.prepare()
            mp.start()
            player = mp
            isPlaying = true
        } catch (e: Exception) {
            isPlaying = false
            AdhanScheduler.noteError(this, "playAdhan: ${e.javaClass.simpleName}")
            stopPlayback()
            stopSelf()
        }
    }

    private fun stopPlayback() {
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
    }

    override fun onDestroy() {
        stopPlayback()
        super.onDestroy()
    }
}
