package com.ghallab.muslimcompanion

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import kotlin.math.abs

/**
 * فاحص خلفي خفيف أصلي عبر Android JobScheduler (بدون أي مكتبات خارجية أو قواعد بيانات Room).
 * يتحقق دورياً كل 15 دقيقة عند توفر الإنترنت بحجم ~35 بايت من وجود إشعارات جديدة من لوحة مسؤول
 * تطبيق إسلام، ويعرضها مباشرة في شريط الإشعارات حتى لو كان التطبيق مغلقاً تماماً.
 */
class AnnouncementSyncJobService : JobService() {

    @Volatile
    private var cancelled = false

    companion object {
        private const val JOB_ID = 94151
        private const val PERIOD_MS = 15L * 60L * 1000L
        private const val SYNC_URL = "https://islam-app.cloud.run/api/sync"
        private const val CHANNEL_ID = "islam_admin_channel"
        private const val PREFS_NAME = "FlutterSharedPreferences"
        // نفس المفتاح النصي المستخدم في DynamicContentNotifier داخل Flutter لمنع التكرار
        private const val KEY_SEEN_CSV = "flutter.islam_seen_ann_csv_v1"
        private const val KEY_BG_VERSION = "flutter.islam_bg_sync_version_v1"

        fun schedule(context: Context) {
            try {
                val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE)
                    as? JobScheduler ?: return
                val existing = scheduler.getPendingJob(JOB_ID)
                if (existing != null) return

                val component = ComponentName(context, AnnouncementSyncJobService::class.java)
                val info = JobInfo.Builder(JOB_ID, component)
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setPeriodic(PERIOD_MS)
                    .setPersisted(true)
                    .build()

                val res = scheduler.schedule(info)
                if (res != JobScheduler.RESULT_SUCCESS) {
                    // بديل بدون setPersisted في حال قيود بعض الأجهزة
                    val fallback = JobInfo.Builder(JOB_ID, component)
                        .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                        .setPeriodic(PERIOD_MS)
                        .build()
                    scheduler.schedule(fallback)
                }
            } catch (_: Throwable) {
                // أمان تام: لا يؤثر أبداً على تشغيل التطبيق
            }
        }
    }

    override fun onStartJob(params: JobParameters?): Boolean {
        cancelled = false
        val worker = Thread {
            var needsReschedule = false
            try {
                needsReschedule = runSync()
            } catch (_: Throwable) {
                needsReschedule = false
            } finally {
                try {
                    jobFinished(params, needsReschedule)
                } catch (_: Throwable) {
                }
            }
        }
        worker.isDaemon = true
        worker.start()
        return true
    }

    override fun onStopJob(params: JobParameters?): Boolean {
        cancelled = true
        return false
    }

    private fun runSync(): Boolean {
        if (cancelled) return false
        val prefs = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val hasSeenKey = prefs.contains(KEY_SEEN_CSV)
        val lastBgVersion = prefs.getLong(KEY_BG_VERSION, 0L)

        var conn: HttpURLConnection? = null
        try {
            val url = URL("$SYNC_URL?sinceVersion=$lastBgVersion")
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 10_000
                readTimeout = 12_000
                setRequestProperty("Accept", "application/json")
            }

            if (cancelled || conn.responseCode != HttpURLConnection.HTTP_OK) {
                return false
            }

            val body = BufferedReader(InputStreamReader(conn.inputStream, Charsets.UTF_8)).use {
                it.readText()
            }
            if (cancelled) return false

            val json = JSONObject(body)
            if (json.optBoolean("unchanged", false)) {
                return false
            }

            val newVersion = json.optLong("contentVersion", lastBgVersion)
            val arr = json.optJSONArray("announcements")

            val seen = LinkedHashSet<String>()
            if (hasSeenKey) {
                val rawSeen = prefs.getString(KEY_SEEN_CSV, "") ?: ""
                rawSeen.split(',').forEach { part ->
                    val trimmed = part.trim()
                    if (trimmed.isNotEmpty()) seen.add(trimmed)
                }
            }

            val fetchedIds = ArrayList<String>()
            val unseenItems = ArrayList<Triple<String, String, String>>()

            if (arr != null) {
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    val id = obj.optString("id", "").trim()
                    val title = obj.optString("title", "").trim()
                    val messageBody = obj.optString("body", "").trim()
                    if (id.isEmpty() || title.isEmpty()) continue
                    fetchedIds.add(id)
                    if (hasSeenKey && !seen.contains(id)) {
                        unseenItems.add(Triple(id, title, messageBody))
                    }
                }
            }

            if (!hasSeenKey) {
                prefs.edit()
                    .putString(KEY_SEEN_CSV, fetchedIds.joinToString(","))
                    .putLong(KEY_BG_VERSION, newVersion)
                    .apply()
                return false
            }

            if (unseenItems.isNotEmpty()) {
                ensureChannel()
                if (canPostNotifications()) {
                    unseenItems.take(3).forEach { (id, title, messageBody) ->
                        postNotification(id, title, messageBody)
                    }
                }
                unseenItems.forEach { (id, _, _) -> seen.add(id) }
            }

            val trimmedSeen = if (seen.size > 80) {
                seen.toList().takeLast(80)
            } else {
                seen.toList()
            }

            prefs.edit()
                .putString(KEY_SEEN_CSV, trimmedSeen.joinToString(","))
                .putLong(KEY_BG_VERSION, newVersion)
                .apply()

            return false
        } catch (_: Throwable) {
            return false
        } finally {
            try {
                conn?.disconnect()
            } catch (_: Throwable) {
            }
        }
    }

    private fun canPostNotifications(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                applicationContext,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) return false
        }
        return NotificationManagerCompat.from(applicationContext).areNotificationsEnabled()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = applicationContext.getSystemService(Context.NOTIFICATION_SERVICE)
                as? NotificationManager ?: return
            val existing = nm.getNotificationChannel(CHANNEL_ID)
            if (existing == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "تنبيهات التحديث والأذكار الجديدة",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "إشعارات التحديثات الجديدة والأذكار المتجددة من تطبيق إسلام"
                }
                nm.createNotificationChannel(channel)
            }
        }
    }

    private fun postNotification(id: String, title: String, body: String) {
        try {
            val launchIntent = Intent(applicationContext, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    PendingIntent.FLAG_IMMUTABLE
                } else {
                    0
                }
            val pendingIntent = PendingIntent.getActivity(
                applicationContext,
                abs(id.hashCode()) % 10_000,
                launchIntent,
                pendingFlags,
            )

            val notification = NotificationCompat.Builder(applicationContext, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_islam)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .build()

            val notifId = 94000 + (abs(id.hashCode()) % 5000)
            NotificationManagerCompat.from(applicationContext).notify(notifId, notification)
        } catch (_: Throwable) {
        }
    }
}
