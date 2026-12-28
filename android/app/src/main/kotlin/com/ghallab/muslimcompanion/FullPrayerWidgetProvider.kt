package com.ghallab.muslimcompanion

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.widget.RemoteViews

class FullPrayerWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val data = PrayerWidgetStorage.load(context)
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            102,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val slotIds = intArrayOf(
            R.id.slot_fajr,
            R.id.slot_sunrise,
            R.id.slot_dhuhr,
            R.id.slot_asr,
            R.id.slot_maghrib,
            R.id.slot_isha,
        )
        val nameIds = intArrayOf(
            R.id.tv_name_fajr,
            R.id.tv_name_sunrise,
            R.id.tv_name_dhuhr,
            R.id.tv_name_asr,
            R.id.tv_name_maghrib,
            R.id.tv_name_isha,
        )
        val timeIds = intArrayOf(
            R.id.tv_time_fajr,
            R.id.tv_time_sunrise,
            R.id.tv_time_dhuhr,
            R.id.tv_time_asr,
            R.id.tv_time_maghrib,
            R.id.tv_time_isha,
        )
        val times = arrayOf(
            data.fajr,
            data.sunrise,
            data.dhuhr,
            data.asr,
            data.maghrib,
            data.isha,
        )

        val goldColor = Color.parseColor("#E8C46A")
        val mutedWhite = Color.parseColor("#CCFFFFFF")

        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_prayer_full)
            views.setTextViewText(R.id.tv_full_city, data.city)
            views.setTextViewText(R.id.tv_full_hijri, data.hijriDate)
            views.setTextViewText(
                R.id.tv_full_next_badge,
                "${data.nextPrayerName} • ${data.nextPrayerTime}",
            )

            for (i in 0..5) {
                views.setTextViewText(timeIds[i], times[i])
                val isNext = i == data.nextPrayerIndex
                views.setInt(
                    slotIds[i],
                    "setBackgroundResource",
                    if (isNext) R.drawable.widget_pill_gold else 0,
                )
                views.setTextColor(nameIds[i], if (isNext) goldColor else mutedWhite)
                views.setTextColor(timeIds[i], if (isNext) goldColor else Color.WHITE)
            }

            views.setOnClickPendingIntent(R.id.widget_full_root, pendingIntent)
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_BOOT_COMPLETED,
            -> PrayerWidgetStorage.refreshAllWidgets(context)
        }
    }
}
