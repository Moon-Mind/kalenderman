package com.example.flutter_application_1

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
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

                val titleIds = intArrayOf(R.id.title_0, R.id.title_1, R.id.title_2, R.id.title_3, R.id.title_4, R.id.title_5, R.id.title_6, R.id.title_7)
                val daysIds = intArrayOf(R.id.days_0, R.id.days_1, R.id.days_2, R.id.days_3, R.id.days_4, R.id.days_5, R.id.days_6, R.id.days_7)
                val dateIds = intArrayOf(R.id.date_0, R.id.date_1, R.id.date_2, R.id.date_3, R.id.date_4, R.id.date_5, R.id.date_6, R.id.date_7)
                val containerIds = intArrayOf(R.id.container_0, R.id.container_1, R.id.container_2, R.id.container_3, R.id.container_4, R.id.container_5, R.id.container_6, R.id.container_7)
                
                for (i in 0..7) {
                    val title = widgetData.getString("title_$i", null)
                    val days = widgetData.getString("days_$i", null)
                    val date = widgetData.getString("date_$i", null)
                    val colorHex = widgetData.getString("color_$i", "#2196F3")

                    if (title != null) {
                        setViewVisibility(containerIds[i], View.VISIBLE)
                        setTextViewText(titleIds[i], title)
                        setTextViewText(daysIds[i], days)
                        setTextViewText(dateIds[i], date)
                        try {
                            setInt(daysIds[i], "setBackgroundColor", Color.parseColor(colorHex))
                        } catch (e: Exception) {
                            setInt(daysIds[i], "setBackgroundColor", Color.BLUE)
                        }
                        
                        if (days == "Heute" || days == "Morgen") {
                            setFloat(daysIds[i], "setTextSize", 7f)
                        } else {
                            setFloat(daysIds[i], "setTextSize", 11f)
                        }
                    } else {
                        setViewVisibility(containerIds[i], View.GONE)
                    }
                }
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
