package com.fekra.app

import android.Manifest
import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.Build
import android.os.Bundle
import android.os.Process
import java.util.Calendar
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val MIC_CHANNEL = "com.fekra.app/mic_permission"
        private const val MIC_REQUEST_CODE = 9001
        private const val USAGE_CHANNEL = "com.fekra.app/usage_stats"
        private const val BANK_CHANNEL = "com.fekra.app/bank_listener"
        private const val BANK_EVENTS = "com.fekra.app/bank_notif_events"
        private const val ADHAN_CHANNEL = "com.fekra.app/adhan"
        private const val POWER_CHANNEL = "fekra/power"
    }

    private var pendingMicResult: MethodChannel.Result? = null
    private var pendingAdhanName: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureAdhanIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureAdhanIntent(intent)
    }

    /** الإشعار الكامل للأذان بيفتح الشاشة دي، وبنبلّغ فلاتر إن الأذان شغال. */
    private fun captureAdhanIntent(incoming: Intent?) {
        if (incoming?.getBooleanExtra("adhan_playing", false) == true) {
            pendingAdhanName = incoming.getStringExtra("adhan_name") ?: "الصلاة"
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val mainHandler = android.os.Handler(android.os.Looper.getMainLooper())
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, BANK_EVENTS)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    BankNotificationListener.eventSink = { payload ->
                        mainHandler.post { events?.success(payload) }
                    }
                }
                override fun onCancel(arguments: Any?) {
                    BankNotificationListener.eventSink = null
                }
            })
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BANK_CHANNEL)
            .setMethodCallHandler { call, result ->
                val prefs = getSharedPreferences(BankNotificationListener.PREFS, Context.MODE_PRIVATE)
                when (call.method) {
                    "isEnabled" -> result.success(
                        NotificationManagerCompat.getEnabledListenerPackages(this).contains(packageName)
                    )
                    "openSettings" -> {
                        try {
                            startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "setWatched" -> {
                        val list = (call.arguments as? List<*>)?.filterIsInstance<String>() ?: emptyList()
                        prefs.edit().putStringSet(BankNotificationListener.KEY_WATCHED, list.toSet()).apply()
                        result.success(true)
                    }
                    "drainQueue" -> {
                        val queued = prefs.getStringSet(BankNotificationListener.KEY_QUEUE, emptySet()) ?: emptySet()
                        prefs.edit().remove(BankNotificationListener.KEY_QUEUE).apply()
                        result.success(queued.toList())
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, USAGE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasUsageAccess" -> result.success(hasUsageAccess())
                    "openUsageAccessSettings" -> {
                        try {
                            startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "getTodayUsage" -> {
                        if (!hasUsageAccess()) {
                            result.success(null)
                        } else {
                            try {
                                result.success(readTodayUsage())
                            } catch (e: Exception) {
                                result.success(null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ADHAN_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedule" -> {
                        val raw = call.arguments as? List<*> ?: emptyList<Any?>()
                        val entries = ArrayList<AdhanScheduler.Entry>()
                        val now = System.currentTimeMillis()
                        for (item in raw) {
                            val map = item as? Map<*, *> ?: continue
                            val at = (map["at"] as? Number)?.toLong() ?: continue
                            if (at <= now) continue
                            val key = map["key"] as? String ?: ""
                            val name = map["name"] as? String ?: "الصلاة"
                            entries.add(AdhanScheduler.Entry(at, key, name))
                        }
                        AdhanScheduler.store(this, entries)
                        val armed = AdhanScheduler.armAll(this)
                        result.success(armed)
                    }
                    "cancel" -> {
                        AdhanScheduler.cancelAll(this)
                        result.success(true)
                    }
                    "stop" -> {
                        try {
                            startService(Intent(this, AdhanService::class.java).apply {
                                action = AdhanService.ACTION_STOP
                            })
                        } catch (e: Exception) {
                            stopService(Intent(this, AdhanService::class.java))
                        }
                        result.success(true)
                    }
                    "preview" -> {
                        val name = call.argument<String>("name") ?: "الصلاة"
                        val service = Intent(this, AdhanService::class.java).apply {
                            action = AdhanService.ACTION_PLAY
                            putExtra("key", "preview")
                            putExtra("name", name)
                        }
                        try {
                            ContextCompat.startForegroundService(this, service)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "isPlaying" -> result.success(AdhanService.isPlaying)
                    "diagnose" -> result.success(AdhanScheduler.diagnose(this))
                    "diagnoseNotifications" -> result.success(NotificationDiagnosticsSnapshot.snapshot(this))
                    "requestExactAlarm" -> {
                        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.S) {
                            try {
                                startActivity(Intent(android.provider.Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                    data = android.net.Uri.parse("package:$packageName")
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                })
                            } catch (_: Exception) {
                            }
                        }
                        result.success(true)
                    }
                    "openBatterySettings" -> {
                        try {
                            startActivity(Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            })
                        } catch (_: Exception) {
                        }
                        result.success(true)
                    }
                    "openNotificationSettings" -> {
                        try {
                            startActivity(Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            })
                        } catch (_: Exception) {
                        }
                        result.success(true)
                    }
                    "setRespectSilent" -> {
                        AdhanScheduler.setRespectSilent(this, call.arguments as? Boolean ?: false)
                        result.success(true)
                    }
                    "consumeLaunch" -> {
                        val name = pendingAdhanName
                        pendingAdhanName = null
                        result.success(name)
                    }
                    else -> result.notImplemented()
                }
            }
        // حالة استثناء البطارية: قراءة حقيقية من النظام عشان شاشة التنبيهات
        // تقول للمستخدم ناقص إيه بدل التخمين.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, POWER_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "isIgnoringBatteryOptimizations") {
                val pm = getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
                result.success(pm.isIgnoringBatteryOptimizations(packageName))
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MIC_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "checkMicPermission" -> {
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.RECORD_AUDIO
                        ) == PackageManager.PERMISSION_GRANTED
                        result.success(if (granted) "granted" else "denied")
                    }
                    "requestMicPermission" -> {
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.RECORD_AUDIO
                        ) == PackageManager.PERMISSION_GRANTED
                        if (granted) {
                            result.success("granted")
                        } else if (pendingMicResult != null) {
                            result.success("pending")
                        } else {
                            pendingMicResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.RECORD_AUDIO),
                                MIC_REQUEST_CODE
                            )
                        }
                    }
                    "openAppSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.fromParts("package", packageName, null)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (requestCode == MIC_REQUEST_CODE) {
            val callback = pendingMicResult
            pendingMicResult = null
            if (callback != null) {
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                if (granted) {
                    callback.success("granted")
                } else {
                    val canAskAgain = ActivityCompat.shouldShowRequestPermissionRationale(
                        this,
                        Manifest.permission.RECORD_AUDIO
                    )
                    callback.success(if (canAskAgain) "denied" else "permanently_denied")
                }
            }
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun hasUsageAccess(): Boolean {
        val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        } else {
            @Suppress("DEPRECATION")
            ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /// Foreground time since local midnight, summed from resume/pause events.
    /// Returns only the total and the top few app names with minutes.
    private fun readTodayUsage(): Map<String, Any> {
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }
        val start = cal.timeInMillis
        val end = System.currentTimeMillis()
        val homePkg = packageManager.resolveActivity(
            Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0
        )?.activityInfo?.packageName
        val skip = setOf(packageName, homePkg, "com.android.systemui")

        val events = usm.queryEvents(start, end)
        val e = UsageEvents.Event()
        val open = HashMap<String, Long>()
        val totals = HashMap<String, Long>()
        while (events.hasNextEvent()) {
            events.getNextEvent(e)
            val pkg = e.packageName ?: continue
            when (e.eventType) {
                1 -> open[pkg] = e.timeStamp // ACTIVITY_RESUMED / MOVE_TO_FOREGROUND
                2 -> open.remove(pkg)?.let { totals[pkg] = (totals[pkg] ?: 0L) + (e.timeStamp - it) } // PAUSED / BACKGROUND
            }
        }
        // An app still in front right now: count up to now, capped at 3 hours
        // so a stuck "resumed" event cannot inflate the total.
        for ((pkg, since) in open) {
            val span = minOf(end - since, 3L * 60 * 60 * 1000)
            totals[pkg] = (totals[pkg] ?: 0L) + span
        }
        val counted = totals.filterKeys { it !in skip }
        val totalMinutes = counted.values.sum() / 60000
        val top = counted.entries.sortedByDescending { it.value }.take(3)
            .filter { it.value >= 60000 }
            .map {
                val label = try {
                    packageManager.getApplicationLabel(packageManager.getApplicationInfo(it.key, 0)).toString()
                } catch (ex: Exception) {
                    it.key
                }
                mapOf("name" to label, "minutes" to (it.value / 60000).toInt())
            }
        return mapOf("totalMinutes" to totalMinutes.toInt(), "topApps" to top)
    }
}
