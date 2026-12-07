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

        /** أول ميعاد لسه مجاش من القايمة اللي كتبها التطبيق. */
        private fun nextEventText(prefs: SharedPreferences, now: Long): String {
            val raw = prefs.getString("widget_events", null) ?: return NO_EVENT
            for (line in raw.split("\n")) {
                val at = line.indexOf('|')
                if (at <= 0) continue
                val epoch = line.substring(0, at).toLongOrNull() ?: continue
                if (epoch < now) continue
                return hm(epoch) + " · " + line.substring(at + 1)
            }
            return NO_EVENT
        }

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

            if (prefs.getBoolean("widget_show_next", true)) {
                views.setViewVisibility(R.id.brief_next_row, View.VISIBLE)
                views.setTextViewText(
                    R.id.brief_next,
                    nextEventText(prefs, System.currentTimeMillis()),
                )
            } else {
                views.setViewVisibility(R.id.brief_next_row, View.GONE)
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
