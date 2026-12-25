package com.adhkari.adhkari

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONArray
import java.text.DateFormat
import java.util.Date
import java.util.TimeZone

class PrayerWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val raw = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
            .getString("prayer_timeline", "[]") ?: "[]"
        val events = try { JSONArray(raw) } catch (_: Exception) { JSONArray() }
        val now = System.currentTimeMillis()
        var next: org.json.JSONObject? = null
        for (i in 0 until events.length()) {
            val event = events.optJSONObject(i) ?: continue
            if (event.optLong("at") > now) { next = event; break }
        }
        for (id in ids) {
            val view = RemoteViews(context.packageName, R.layout.prayer_widget)
            view.setTextViewText(R.id.widget_label, next?.optString("label") ?: "اذكاري")
            view.setTextViewText(R.id.widget_prayer, next?.optString("name") ?: "افتح التطبيق")
            val time = next?.let {
                val format = DateFormat.getTimeInstance(DateFormat.SHORT)
                format.timeZone = TimeZone.getTimeZone(it.optString("zone"))
                format.format(Date(it.optLong("at")))
            }
            view.setTextViewText(R.id.widget_time, if (next == null) "" else "${next.optString("city")} · $time")
            val launch = Intent(context, MainActivity::class.java)
            view.setOnClickPendingIntent(R.id.widget_root, PendingIntent.getActivity(context, 0, launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            manager.updateAppWidget(id, view)
        }
        if (next != null && ids.isNotEmpty()) {
            val intent = Intent(context, PrayerWidgetProvider::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS,
                    manager.getAppWidgetIds(ComponentName(context, PrayerWidgetProvider::class.java)))
            }
            val pending = PendingIntent.getBroadcast(context, 17, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarms.setAndAllowWhileIdle(AlarmManager.RTC, next.optLong("at") + 1000, pending)
        }
    }
    override fun onDisabled(context: Context) {
        val intent = Intent(context, PrayerWidgetProvider::class.java).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
        }
        val pending = PendingIntent.getBroadcast(context, 17, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pending)
    }
}
