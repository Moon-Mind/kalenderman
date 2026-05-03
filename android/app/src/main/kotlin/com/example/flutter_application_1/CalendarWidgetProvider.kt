package com.example.flutter_application_1

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class CalendarWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_layout).apply {
                val lastUpdate = widgetData.getString("update_time", "--:--")
                setTextViewText(R.id.widget_update_time, "Upd: $lastUpdate")

                val intent = Intent(context, TimelineRemoteViewsService::class.java)
                setRemoteAdapter(R.id.widget_list, intent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
