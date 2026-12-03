package com.example.fekra

import android.app.Notification
import android.content.Context
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONObject

/**
 * Reads bank/wallet notifications, but ONLY for the packages the user picked
 * inside the app (stored in [PREFS]). Raw title/text are handed to Flutter,
 * which parses them on-device. Nothing is uploaded: the parsed transaction is
 * the only thing that ever reaches the user's own cloud sync, and only after
 * they confirm it in the app.
 */
class BankNotificationListener : NotificationListenerService() {
    companion object {
        const val PREFS = "fekra_bank_listener"
        const val KEY_WATCHED = "watched_packages"
        const val KEY_QUEUE = "pending_notifications"
        const val MAX_QUEUE = 50

        /** Live delivery while the Flutter engine is attached. Runs on main thread. */
        @Volatile
        var eventSink: ((String) -> Unit)? = null

        fun watchedPackages(context: Context): Set<String> =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getStringSet(KEY_WATCHED, emptySet()) ?: emptySet()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        try {
            val pkg = sbn.packageName ?: return
            val watched = watchedPackages(this)
            if (watched.isEmpty() || !watched.contains(pkg)) return

            val extras = sbn.notification?.extras ?: return
            val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
            val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim().orEmpty()
            val big = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim().orEmpty()
            val body = if (big.length > text.length) big else text
            if (title.isEmpty() && body.isEmpty()) return

            val item = JSONObject()
                .put("pkg", pkg)
                .put("title", title)
                .put("body", body)
                .put("ts", sbn.postTime)
                .toString()

            // Queue for the next app launch in case the engine is not running.
            val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val queue = LinkedHashSet(prefs.getStringSet(KEY_QUEUE, emptySet()) ?: emptySet())
            queue.add(item)
            while (queue.size > MAX_QUEUE) {
                queue.remove(queue.first())
            }
            prefs.edit().putStringSet(KEY_QUEUE, queue).apply()

            // Live delivery when the app is in memory.
            eventSink?.invoke(item)
        } catch (_: Exception) {
            // Never crash the listener service on a malformed notification.
        }
    }
}
