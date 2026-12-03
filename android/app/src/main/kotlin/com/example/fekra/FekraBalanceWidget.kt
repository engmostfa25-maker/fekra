package com.example.fekra

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/// Home screen widget: app name, current balance, today's spend.
/// Data is written from Dart via HomeWidget.saveWidgetData; tapping the
/// widget opens the app.
class FekraBalanceWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val prefs = widgetData
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_balance)
            views.setTextViewText(
                R.id.widget_balance,
                prefs.getString("widget_balance", "--"))
            views.setTextViewText(
                R.id.widget_today,
                prefs.getString("widget_today", "--"))
            val openApp = HomeWidgetLaunchIntent.getActivity(
                context, MainActivity::class.java)
            views.setOnClickPendingIntent(R.id.widget_balance, openApp)
            views.setOnClickPendingIntent(R.id.widget_title, openApp)
            views.setOnClickPendingIntent(R.id.widget_today, openApp)
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
    }
}
