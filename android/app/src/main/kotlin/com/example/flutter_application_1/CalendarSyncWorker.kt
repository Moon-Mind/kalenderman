package com.example.flutter_application_1

import android.content.ContentResolver
import android.content.ContentUris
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
            val prefs = HomeWidgetPlugin.getData(applicationContext)
            
            val lookaheadDays = prefs.getInt("settings_lookahead", 182)
            val selectedCalendarsJson = prefs.getString("settings_selected_calendars", null)
            val selectedCalendarIds = if (selectedCalendarsJson != null) {
                val array = JSONArray(selectedCalendarsJson)
                List(array.length()) { array.getString(it) }
            } else null

            preloadCalendarData()
            val events = fetchDeviceCalendarEvents(lookaheadDays, selectedCalendarIds)
            
            val tasksJson = prefs.getString("saved_tasks", null)
            val tasks = fetchTasks(tasksJson)
            
            val timelineData = buildTimelineData(events, tasks)

            val currentIsDark = prefs.getBoolean("is_dark_mode", false)
            val currentPrimary = prefs.getString("primary_color", if (currentIsDark) "#D0BCFF" else "#6750A4") ?: "#6750A4"

            prefs.edit()
                .putString("timeline_json", timelineData.toString())
                .putString("update_time", SimpleDateFormat("HH:mm", Locale.GERMANY).format(Date()))
                .putBoolean("is_dark_mode", currentIsDark)
                .putString("primary_color", currentPrimary)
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

    private fun fetchDeviceCalendarEvents(lookaheadDays: Int, selectedCalendarIds: List<String>?): List<CalendarEvent> {
        val cr: ContentResolver = applicationContext.contentResolver
        val events = mutableListOf<CalendarEvent>()

        val calMap = mutableMapOf<Long, Int>()

        var selection = "${CalendarContract.Calendars.VISIBLE} = 1"
        if (selectedCalendarIds != null && selectedCalendarIds.isNotEmpty()) {
            selection = "${CalendarContract.Calendars._ID} IN (${selectedCalendarIds.joinToString(",")})"
        }

        val calendarsCursor = cr.query(
            CalendarContract.Calendars.CONTENT_URI,
            arrayOf(
                CalendarContract.Calendars._ID,
                CalendarContract.Calendars.CALENDAR_COLOR
            ),
            selection,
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
        end.add(Calendar.DAY_OF_YEAR, lookaheadDays)

        // Use Instances URI to properly expand recurring events into individual occurrences
        val instancesUri = CalendarContract.Instances.CONTENT_URI.buildUpon()
        ContentUris.appendId(instancesUri, today.timeInMillis)
        ContentUris.appendId(instancesUri, end.timeInMillis)
        val cursor = cr.query(
            instancesUri.build(),
            arrayOf(
                CalendarContract.Events.TITLE,
                CalendarContract.Instances.BEGIN,
                CalendarContract.Events.CALENDAR_ID,
                CalendarContract.Events.EVENT_LOCATION,
                CalendarContract.Instances.ALL_DAY
            ),
            "${CalendarContract.Events.CALENDAR_ID} IN ($idsArray) AND " +
                    "${CalendarContract.Events.DELETED} = 0",
            null,
            "${CalendarContract.Instances.BEGIN} ASC"
        )

        cursor?.use { c ->
            while (c.moveToNext()) {
                val title = c.getString(0) ?: "Unbenannt"
                val begin = c.getLong(1)
                val calId = c.getLong(2)
                val location = c.getString(3) ?: ""
                val isAllDay = c.getInt(4) != 0
                val color = calMap[calId] ?: Color.parseColor("#2196F3")
                events.add(CalendarEvent(title, begin, color, location, isAllDay))
            }
        }

        return events
    }

    private fun fetchTasks(tasksJson: String?): List<TaskItem> {
        if (tasksJson == null) return emptyList()
        val tasks = mutableListOf<TaskItem>()
        try {
            val array = JSONArray(tasksJson)
            val isoFormat = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US)
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                if (!obj.getBoolean("isDone")) {
                    val title = obj.getString("title")
                    val dueDateStr = obj.getString("dueDate")
                    val date = isoFormat.parse(dueDateStr.take(19)) // Take first 19 chars for yyyy-MM-ddTHH:mm:ss
                    if (date != null) {
                        tasks.add(TaskItem(title, date.time))
                    }
                }
            }
        } catch (e: Exception) {
            android.util.Log.e("CalendarSyncWorker", "Error parsing tasks", e)
        }
        return tasks
    }

    private fun isInCurrentWeek(timeMillis: Long): Boolean {
        val now = Calendar.getInstance()
        val dayOfWeek = now.get(Calendar.DAY_OF_WEEK)
        val diffToMonday = if (dayOfWeek == Calendar.SUNDAY) -6 else Calendar.MONDAY - dayOfWeek
        val monday = Calendar.getInstance().apply {
            timeInMillis = now.timeInMillis
            add(Calendar.DAY_OF_MONTH, diffToMonday)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val sunday = Calendar.getInstance().apply {
            timeInMillis = monday.timeInMillis
            add(Calendar.DAY_OF_MONTH, 6)
            set(Calendar.HOUR_OF_DAY, 23)
            set(Calendar.MINUTE, 59)
            set(Calendar.SECOND, 59)
            set(Calendar.MILLISECOND, 999)
        }
        val target = Calendar.getInstance().apply { timeInMillis = timeMillis }
        return target >= monday && target <= sunday
    }

    private val weekdayAbbrevs = arrayOf("So", "Mo", "Di", "Mi", "Do", "Fr", "Sa")

    private fun getWeekdayAbbrev(timeMillis: Long): String {
        val cal = Calendar.getInstance().apply { timeInMillis = timeMillis }
        val dayIndex = cal.get(Calendar.DAY_OF_WEEK) - 1
        return weekdayAbbrevs.getOrElse(dayIndex) { "?" }
    }

    private fun buildTimelineData(events: List<CalendarEvent>, tasks: List<TaskItem>): JSONArray {
        val allItems = mutableListOf<TimelineItem>()

        for (event in events) {
            allItems.add(TimelineItem(event.title, event.startMillis, event.color, true, event.location, event.isAllDay))
        }
        for (task in tasks) {
            allItems.add(TimelineItem(task.title, task.dueDateMillis, Color.parseColor("#2196F3"), false))
        }

        allItems.sortBy { it.timeMillis }

        val timeline = JSONArray()
        val now = Calendar.getInstance()
        val today = Calendar.getInstance().apply {
            set(now.get(Calendar.YEAR), now.get(Calendar.MONTH), now.get(Calendar.DAY_OF_MONTH), 0, 0, 0)
        }

        for (item in allItems) {
            val itemCal = Calendar.getInstance().apply { timeInMillis = item.timeMillis }
            val itemDay = Calendar.getInstance().apply {
                set(itemCal.get(Calendar.YEAR), itemCal.get(Calendar.MONTH), itemCal.get(Calendar.DAY_OF_MONTH), 0, 0, 0)
            }

            val dayDiff = ((itemDay.timeInMillis - today.timeInMillis) / (1000 * 60 * 60 * 24)).toInt()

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
                    urgencyColor = item.color
                }
            }

            val hasTime = !item.isAllDay && (itemCal.get(Calendar.HOUR_OF_DAY) != 0 || itemCal.get(Calendar.MINUTE) != 0)
            val timeStr = if (hasTime) {
                SimpleDateFormat("HH:mm", Locale.GERMANY).format(Date(item.timeMillis))
            } else ""

            val dateText: String
            if (isInCurrentWeek(item.timeMillis) && dayDiff > 1) {
                val abbrev = getWeekdayAbbrev(item.timeMillis)
                dateText = "${if (item.isEvent) "Termin" else "Aufgabe"} • $abbrev"
            } else {
                val dateFormat = SimpleDateFormat("EEE, d. MMM", Locale.GERMANY)
                dateText = "${if (item.isEvent) "Termin" else "Aufgabe"} • ${dateFormat.format(Date(item.timeMillis))}"
            }

            val obj = JSONObject().apply {
                put("title", item.title)
                put("days", daysText)
                put("date", dateText)
                put("color", String.format("#%08X", urgencyColor))
                put("time", timeStr)
                put("ort", item.location)
            }

            timeline.put(obj)
        }

        return timeline
    }

    private fun triggerWidgetUpdate() {
        val context = applicationContext
        val appWidgetManager = android.appwidget.AppWidgetManager.getInstance(context)
        val componentName = android.content.ComponentName(context, CalendarWidgetProvider::class.java)
        val appWidgetIds = appWidgetManager.getAppWidgetIds(componentName)

        // Notify the list adapter to reload data from SharedPreferences
        appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetIds, R.id.widget_list)

        // Trigger full widget layout update (theme, title, etc.)
        val intent = Intent(context, CalendarWidgetProvider::class.java)
        intent.action = "android.appwidget.action.APPWIDGET_UPDATE"
        intent.putExtra(android.appwidget.AppWidgetManager.EXTRA_APPWIDGET_IDS, appWidgetIds)
        context.sendBroadcast(intent)
    }

    data class CalendarEvent(
        val title: String,
        val startMillis: Long,
        val color: Int,
        val location: String = "",
        val isAllDay: Boolean = false
    )

    data class TaskItem(
        val title: String,
        val dueDateMillis: Long
    )

    data class TimelineItem(
        val title: String,
        val timeMillis: Long,
        val color: Int,
        val isEvent: Boolean,
        val location: String = "",
        val isAllDay: Boolean = false
    )
}
