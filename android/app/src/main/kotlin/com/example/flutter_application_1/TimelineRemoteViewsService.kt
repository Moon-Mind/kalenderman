package com.example.flutter_application_1

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray

class TimelineRemoteViewsService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        return TimelineRemoteViewsFactory(this.applicationContext, intent)
    }
}

class TimelineRemoteViewsFactory(
    private val context: Context,
    intent: Intent
) : RemoteViewsService.RemoteViewsFactory {

    private var timelineData = JSONArray()
    private var isDarkMode = false
    private var primaryColor = "#6750A4"

    override fun onCreate() {}

    override fun onDataSetChanged() {
        val prefs = HomeWidgetPlugin.getData(context)
        val json = prefs.getString("timeline_json", null)
        isDarkMode = prefs.getBoolean("is_dark_mode", false)
        primaryColor = prefs.getString("primary_color", if (isDarkMode) "#D0BCFF" else "#6750A4") ?: "#6750A4"
        if (json != null) {
            try {
                timelineData = JSONArray(json)
            } catch (e: Exception) {
                timelineData = JSONArray()
            }
        }
    }

    override fun onDestroy() {}

    override fun getCount(): Int = timelineData.length()

    override fun getViewAt(position: Int): RemoteViews {
        val item = timelineData.getJSONObject(position)
        val title = item.getString("title")
        val days = item.getString("days")
        val date = item.getString("date")
        val colorHex = item.optString("color", "#2196F3")
        val timeStr = item.optString("time", "")
        val ortStr = item.optString("ort", "")

        val titleColor = if (isDarkMode) "#E0E0E0" else "#212121"
        val dateColor = if (isDarkMode) "#9E9E9E" else "#757575"
        val subColor = if (isDarkMode) "#757575" else "#9E9E9E"

        val views = RemoteViews(context.packageName, R.layout.widget_list_item).apply {
            setTextViewText(R.id.item_title, title)
            setTextViewText(R.id.item_date, date)
            setTextViewText(R.id.item_days, days)
            setTextColor(R.id.item_title, Color.parseColor(titleColor))
            setTextColor(R.id.item_date, Color.parseColor(dateColor))

            if (timeStr.isNotEmpty()) {
                setTextViewText(R.id.item_time, timeStr)
                setTextColor(R.id.item_time, Color.parseColor(subColor))
                setViewVisibility(R.id.item_time, android.view.View.VISIBLE)
            } else {
                setViewVisibility(R.id.item_time, android.view.View.GONE)
            }

            if (ortStr.isNotEmpty()) {
                setTextViewText(R.id.item_ort, ortStr)
                setTextColor(R.id.item_ort, Color.parseColor(subColor))
                setViewVisibility(R.id.item_ort, android.view.View.VISIBLE)
            } else {
                setViewVisibility(R.id.item_ort, android.view.View.GONE)
            }

            try {
                setInt(R.id.item_days, "setBackgroundColor", Color.parseColor(colorHex))
            } catch (e: Exception) {
                setInt(R.id.item_days, "setBackgroundColor", Color.parseColor(primaryColor))
            }

            if (days == "Heute" || days == "Morgen") {
                setFloat(R.id.item_days, "setTextSize", 7f)
            } else {
                setFloat(R.id.item_days, "setTextSize", 11f)
            }

            val fillIntent = Intent().apply {
                putExtra("widget_event_title", title)
                putExtra("widget_event_position", position)
            }
            setOnClickFillInIntent(R.id.widget_list_item, fillIntent)
        }

        return views
    }

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long = position.toLong()

    override fun hasStableIds(): Boolean = false
}
