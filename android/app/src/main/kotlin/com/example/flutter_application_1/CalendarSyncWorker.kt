package com.example.flutter_application_1

import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.database.Cursor
import android.graphics.Color
import android.provider.CalendarContract
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.concurrent.TimeUnit

class CalendarSyncWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {

    companion object {
        private const val WORK_NAME = "calendar_sync_worker"
        private const val LOOKAHEAD_DAYS = 30

        fun schedule(context: Context) {
            val request = PeriodicWorkRequestBuilder<CalendarSyncWorker>(
                30, TimeUnit.MINUTES
            ).build()

            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                WORK_NAME,
                ExistingPeriodicWorkPolicy.KEEP,
                request
            )
        }

        fun cancel(context: Context) {
            WorkManager.getInstance(context).cancelUniqueWork(WORK_NAME)
        }
    }

    override suspend fun doWork(): Result {
        return try {
            preloadCalendarData()
            val events = fetchDeviceCalendarEvents()
            val timelineJson = buildTimelineJson(events)

            val prefs = HomeWidgetPlugin.getData(applicationContext)
            prefs.edit()
                .putString("timeline_json", timelineJson.toString())
                .putString("update_time", SimpleDateFormat("HH:mm", Locale.GERMANY).format(Date()))
                .apply()

            triggerWidgetUpdate()
            Result.success()
        } catch (e: Exception) {
            android.util.Log.e("CalendarSyncWorker", "Sync failed", e)
            Result.retry()
        }
    }

    private fun preloadCalendarData() {
        val cr: ContentResolver = applicationContext.contentResolver
        val cursor = cr.query(
            CalendarContract.Calendars.CONTENT_URI,
            arrayOf(CalendarContract.Calendars._ID),
            "${CalendarContract.Calendars.VISIBLE} = 1",
            null, null
        )
        cursor?.close()
    }

    private fun fetchDeviceCalendarEvents(): List<CalendarEvent> {
        val cr: ContentResolver = applicationContext.contentResolver
        val events = mutableListOf<CalendarEvent>()

        val calMap = mutableMapOf<Long, Int>()

        val calendarsCursor = cr.query(
            CalendarContract.Calendars.CONTENT_URI,
            arrayOf(
                CalendarContract.Calendars._ID,
                CalendarContract.Calendars.CALENDAR_COLOR
            ),
            "${CalendarContract.Calendars.VISIBLE} = 1",
            null, null
        )

        calendarsCursor?.use { c ->
            while (c.moveToNext()) {
                calMap[c.getLong(0)] = c.getInt(1)
            }
        }

        if (calMap.isEmpty()) return events

        val idsArray = calMap.keys.joinToString(",")

        val now = Calendar.getInstance()
        val today = Calendar.getInstance().apply {
            set(now.get(Calendar.YEAR), now.get(Calendar.MONTH), now.get(Calendar.DAY_OF_MONTH), 0, 0, 0)
        }
        val end = today.clone() as Calendar
        end.add(Calendar.DAY_OF_YEAR, LOOKAHEAD_DAYS)

        val cursor = cr.query(
            CalendarContract.Events.CONTENT_URI,
            arrayOf(
                CalendarContract.Events.TITLE,
                CalendarContract.Events.DTSTART,
                CalendarContract.Events.CALENDAR_ID
            ),
            "${CalendarContract.Events.CALENDAR_ID} IN ($idsArray) AND " +
                    "${CalendarContract.Events.DTSTART} >= ? AND " +
                    "${CalendarContract.Events.DTSTART} <= ? AND " +
                    "${CalendarContract.Events.DELETED} = 0",
            arrayOf(today.timeInMillis.toString(), end.timeInMillis.toString()),
            "${CalendarContract.Events.DTSTART} ASC"
        )

        cursor?.use { c ->
            while (c.moveToNext()) {
                val title = c.getString(0) ?: "Unbenannt"
                val dtStart = c.getLong(1)
                val calId = c.getLong(2)
                val color = calMap[calId] ?: Color.parseColor("#2196F3")
                events.add(CalendarEvent(title, dtStart, color))
            }
        }

        return events
    }

    private fun buildTimelineJson(events: List<CalendarEvent>): JSONArray {
        val timeline = JSONArray()
        val now = Calendar.getInstance()
        val today = Calendar.getInstance().apply {
            set(now.get(Calendar.YEAR), now.get(Calendar.MONTH), now.get(Calendar.DAY_OF_MONTH), 0, 0, 0)
        }

        for (event in events) {
            val eventCal = Calendar.getInstance().apply { timeInMillis = event.startMillis }
            val eventDay = Calendar.getInstance().apply {
                set(eventCal.get(Calendar.YEAR), eventCal.get(Calendar.MONTH), eventCal.get(Calendar.DAY_OF_MONTH), 0, 0, 0)
            }

            val dayDiff = ((eventDay.timeInMillis - today.timeInMillis) / (1000 * 60 * 60 * 24)).toInt()

            val daysText: String
            var urgencyColor: Int

            when {
                dayDiff < 0 -> {
                    daysText = "✓"
                    urgencyColor = Color.parseColor("#9E9E9E")
                }
                dayDiff == 0 -> {
                    daysText = "Heute"
                    urgencyColor = Color.parseColor("#FF5252")
                }
                dayDiff == 1 -> {
                    daysText = "Morgen"
                    urgencyColor = Color.parseColor("#FF9800")
                }
                else -> {
                    daysText = dayDiff.toString()
                    urgencyColor = event.color
                }
            }

            val dateFormat = SimpleDateFormat("EEE, d. MMM", Locale.GERMANY)
            val dateText = "Termin • ${dateFormat.format(Date(event.startMillis))}"

            val obj = JSONObject().apply {
                put("title", event.title)
                put("days", daysText)
                put("date", dateText)
                put("color", String.format("#%08X", urgencyColor))
            }

            timeline.put(obj)
        }

        return timeline
    }

    private fun triggerWidgetUpdate() {
        val intent = Intent(applicationContext, CalendarWidgetProvider::class.java)
        intent.action = "android.appwidget.action.APPWIDGET_UPDATE"
        val ids = android.appwidget.AppWidgetManager.getInstance(applicationContext)
            .getAppWidgetIds(android.content.ComponentName(applicationContext, CalendarWidgetProvider::class.java))
        intent.putExtra(android.appwidget.AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
        applicationContext.sendBroadcast(intent)
    }

    data class CalendarEvent(
        val title: String,
        val startMillis: Long,
        val color: Int
    )
}
