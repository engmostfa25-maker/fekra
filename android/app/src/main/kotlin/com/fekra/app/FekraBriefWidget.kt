package com.fekra.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar

/**
 * ويدجت «موجز النهاردة»: أهم حاجة النهاردة، أقرب ميعاد، وفاضلك كام.
 *
 * الداتا بتتكتب من Dart (HomeWidgetService) وبتتقرا هنا من غير ما التطبيق يفتح.
 * أقرب ميعاد بيتحسب وقت الرسم نفسه من قايمة المواعيد، عشان الويدجت ميعرضش
 * ميعاد عدى لو التطبيق مقفول. الضغط على الويدجت بيفتح الموجز.
 */
class FekraBriefWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, buildViews(context, widgetData))
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
    }

    companion object {
        private const val EMPTY_PRIORITY = "مفيش حاجة مستعجلة النهاردة"
        private const val NO_EVENT = "مفيش مواعيد قدامك"

        /**
         * أول ميعاد لسه مجاش، بعد الميعاد اللي الأولوية اختارته (ده أصلاً
         * مكتوب في السطر الكبير). null يعني مفيش ميعاد تاني، فالسطر بيتشال.
         */
        private fun nextEventText(prefs: SharedPreferences, now: Long): String? {
            val raw = prefs.getString("widget_events", null)
            if (raw.isNullOrBlank()) return NO_EVENT
            val skip = prefs.getString("widget_priority_epoch", null)?.toLongOrNull() ?: 0L
            for (line in raw.split("\n")) {
                val at = line.indexOf('|')
                if (at <= 0) continue
                val epoch = line.substring(0, at).toLongOrNull() ?: continue
                if (epoch < now) continue
                if (epoch == skip) continue
                return dayPrefix(epoch, now) + hm(epoch) + " · " + line.substring(at + 1)
            }
            return null
        }

        /** «بكرة» أو التاريخ لو الميعاد مش النهاردة، عشان السطر ميبقاش مضلل. */
        private fun dayPrefix(epoch: Long, now: Long): String {
            val a = Calendar.getInstance()
            a.timeInMillis = now
            val b = Calendar.getInstance()
            b.timeInMillis = epoch
            if (sameDay(a, b)) return ""
            val next = Calendar.getInstance()
            next.timeInMillis = now
            next.add(Calendar.DAY_OF_YEAR, 1)
            if (sameDay(next, b)) return "بكرة "
            return b.get(Calendar.DAY_OF_MONTH).toString() + "/" +
                (b.get(Calendar.MONTH) + 1).toString() + " "
        }

        private fun sameDay(a: Calendar, b: Calendar): Boolean =
            a.get(Calendar.YEAR) == b.get(Calendar.YEAR) &&
                a.get(Calendar.DAY_OF_YEAR) == b.get(Calendar.DAY_OF_YEAR)

        private fun hm(epoch: Long): String {
            val c = Calendar.getInstance()
            c.timeInMillis = epoch
            val h = c.get(Calendar.HOUR).let { if (it == 0) 12 else it }
            val m = c.get(Calendar.MINUTE).toString().padStart(2, '0')
            val suffix = if (c.get(Calendar.AM_PM) == Calendar.AM) "ص" else "م"
            return "$h:$m $suffix"
        }

        fun buildViews(context: Context, prefs: SharedPreferences): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_brief)

            val priority = prefs.getString("widget_priority", null)
            views.setTextViewText(
                R.id.brief_priority,
                if (priority.isNullOrBlank()) EMPTY_PRIORITY else priority,
            )

            if (prefs.getBoolean("widget_show_balance", true)) {
                val money = prefs.getString("widget_money", null)
                views.setViewVisibility(R.id.brief_money, View.VISIBLE)
                views.setTextViewText(R.id.brief_money, money ?: "")
            } else {
                views.setViewVisibility(R.id.brief_money, View.GONE)
            }

            val next = if (prefs.getBoolean("widget_show_next", true)) {
                nextEventText(prefs, System.currentTimeMillis())
            } else {
                null
            }
            if (next == null) {
                views.setViewVisibility(R.id.brief_next_row, View.GONE)
            } else {
                views.setViewVisibility(R.id.brief_next_row, View.VISIBLE)
                views.setTextViewText(R.id.brief_next, next)
            }

            if (prefs.getBoolean("widget_show_quick", true)) {
                views.setViewVisibility(R.id.brief_actions, View.VISIBLE)
                views.setOnClickPendingIntent(
                    R.id.brief_action_brief,
                    HomeWidgetLaunchIntent.getActivity(
                        context, MainActivity::class.java, Uri.parse("fekra://daily_brief"),
                    ),
                )
                views.setOnClickPendingIntent(
                    R.id.brief_action_add,
                    HomeWidgetLaunchIntent.getActivity(
                        context, MainActivity::class.java, Uri.parse("fekra://quick_add"),
                    ),
                )
            } else {
                views.setViewVisibility(R.id.brief_actions, View.GONE)
            }

            // أي حتة تانية في الويدجت تفتح الموجز.
            val openBrief = HomeWidgetLaunchIntent.getActivity(
                context, MainActivity::class.java, Uri.parse("fekra://daily_brief"),
            )
            views.setOnClickPendingIntent(R.id.widget_brief_root, openBrief)
            return views
        }
    }
}
