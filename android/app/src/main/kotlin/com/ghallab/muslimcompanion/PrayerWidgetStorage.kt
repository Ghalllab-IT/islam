package com.ghallab.muslimcompanion

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent

data class PrayerWidgetPayload(
    val city: String,
    val hijriDate: String,
    val nextPrayerName: String,
    val nextPrayerTime: String,
    val nextPrayerIndex: Int,
    val fajr: String,
    val sunrise: String,
    val dhuhr: String,
    val asr: String,
    val maghrib: String,
    val isha: String,
    val prayerEpochs: LongArray,
)

object PrayerWidgetStorage {
    private const val PREFS_NAME = "islam_prayer_widget_prefs"

    fun save(context: Context, args: Map<*, *>) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val epochsList = (args["prayerEpochs"] as? List<*>) ?: emptyList<Any>()
        val epochsCsv = epochsList.joinToString(",") { (it as? Number)?.toLong()?.toString() ?: "0" }

        prefs.edit()
            .putString("city", args["city"] as? String ?: "صنعاء")
            .putString("hijriDate", args["hijriDate"] as? String ?: "")
            .putString("nextPrayerName", args["nextPrayerName"] as? String ?: "الفجر")
            .putString("nextPrayerTime", args["nextPrayerTime"] as? String ?: "--:--")
            .putInt("nextPrayerIndex", (args["nextPrayerIndex"] as? Number)?.toInt() ?: 0)
            .putString("fajr", args["fajr"] as? String ?: "--:--")
            .putString("sunrise", args["sunrise"] as? String ?: "--:--")
            .putString("dhuhr", args["dhuhr"] as? String ?: "--:--")
            .putString("asr", args["asr"] as? String ?: "--:--")
            .putString("maghrib", args["maghrib"] as? String ?: "--:--")
            .putString("isha", args["isha"] as? String ?: "--:--")
            .putString("prayerEpochs", epochsCsv)
            .apply()
    }

    fun load(context: Context): PrayerWidgetPayload {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val city = prefs.getString("city", "صنعاء، اليمن") ?: "صنعاء، اليمن"
        val hijriDate = prefs.getString("hijriDate", "تطبيق إسلام") ?: "تطبيق إسلام"
        val fajr = prefs.getString("fajr", "--:--") ?: "--:--"
        val sunrise = prefs.getString("sunrise", "--:--") ?: "--:--"
        val dhuhr = prefs.getString("dhuhr", "--:--") ?: "--:--"
        val asr = prefs.getString("asr", "--:--") ?: "--:--"
        val maghrib = prefs.getString("maghrib", "--:--") ?: "--:--"
        val isha = prefs.getString("isha", "--:--") ?: "--:--"

        val epochsRaw = prefs.getString("prayerEpochs", "") ?: ""
        val epochs = epochsRaw.split(",").mapNotNull { it.toLongOrNull() }.toLongArray()

        var nextIdx = prefs.getInt("nextPrayerIndex", 0)
        var nextName = prefs.getString("nextPrayerName", "الفجر") ?: "الفجر"
        var nextTime = prefs.getString("nextPrayerTime", fajr) ?: fajr

        // تحديث الصلاة القادمة تلقائياً بناءً على الوقت الحالي حتى دون فتح التطبيق
        if (epochs.size == 6) {
            val nowMs = System.currentTimeMillis()
            val names = arrayOf("الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء")
            val times = arrayOf(fajr, sunrise, dhuhr, asr, maghrib, isha)
            val found = epochs.indexOfFirst { it > nowMs }
            if (found in 0..5) {
                nextIdx = found
                nextName = names[found]
                nextTime = times[found]
            } else {
                nextIdx = 0
                nextName = names[0]
                nextTime = times[0]
            }
        }

        return PrayerWidgetPayload(
            city = city,
            hijriDate = hijriDate,
            nextPrayerName = nextName,
            nextPrayerTime = nextTime,
            nextPrayerIndex = nextIdx,
            fajr = fajr,
            sunrise = sunrise,
            dhuhr = dhuhr,
            asr = asr,
            maghrib = maghrib,
            isha = isha,
            prayerEpochs = epochs,
        )
    }

    fun refreshAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)

        val compactComponent = ComponentName(context, CompactPrayerWidgetProvider::class.java)
        val compactIds = manager.getAppWidgetIds(compactComponent)
        if (compactIds.isNotEmpty()) {
            val intent = Intent(context, CompactPrayerWidgetProvider::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, compactIds)
            }
            context.sendBroadcast(intent)
        }

        val fullComponent = ComponentName(context, FullPrayerWidgetProvider::class.java)
        val fullIds = manager.getAppWidgetIds(fullComponent)
        if (fullIds.isNotEmpty()) {
            val intent = Intent(context, FullPrayerWidgetProvider::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, fullIds)
            }
            context.sendBroadcast(intent)
        }
    }
}
