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

    override fun onCreate() {}

    override fun onDataSetChanged() {
        val prefs = HomeWidgetPlugin.getData(context)
        val json = prefs.getString("timeline_json", null)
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

        val views = RemoteViews(context.packageName, R.layout.widget_list_item).apply {
            setTextViewText(R.id.item_title, title)
            setTextViewText(R.id.item_date, date)
            setTextViewText(R.id.item_days, days)

            try {
                setInt(R.id.item_days, "setBackgroundColor", Color.parseColor(colorHex))
            } catch (e: Exception) {
                setInt(R.id.item_days, "setBackgroundColor", Color.BLUE)
            }

            if (days == "Heute" || days == "Morgen") {
                setFloat(R.id.item_days, "setTextSize", 7f)
            } else {
                setFloat(R.id.item_days, "setTextSize", 11f)
            }
        }

        return views
    }

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long = position.toLong()

    override fun hasStableIds(): Boolean = false
}
