package com.example.flutter_application_1

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class CalendarWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val isDark = widgetData.getBoolean("is_dark_mode", false)
        val bgColor = if (isDark) "#1E1E1E" else "#FFFFFF"
        val primaryRaw = widgetData.getString("primary_color", if (isDark) "#D0BCFF" else "#6750A4") ?: "#6750A4"
        val timeColor = if (isDark) "#9E9E9E" else "#9E9E9E"

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_layout).apply {
                val lastUpdate = widgetData.getString("update_time", "--:--")
                setTextViewText(R.id.widget_update_time, lastUpdate)
                setInt(R.id.widget_layout, "setBackgroundColor", android.graphics.Color.parseColor(bgColor))
                setTextColor(R.id.widget_title, android.graphics.Color.parseColor(primaryRaw))
                setTextColor(R.id.widget_update_time, android.graphics.Color.parseColor(timeColor))

                val intent = Intent(context, TimelineRemoteViewsService::class.java)
                setRemoteAdapter(R.id.widget_list, intent)

                val launchIntent = HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
                setOnClickPendingIntent(R.id.widget_layout, launchIntent)
            }

            val itemIntent = Intent(context, MainActivity::class.java)
            val itemPendingIntent = PendingIntent.getActivity(
                context, 1, itemIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setPendingIntentTemplate(R.id.widget_list, itemPendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
        CalendarSyncWorker.schedule(context)
    }
}
