package com.dailydrop.daily_drop

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import java.net.HttpURLConnection
import java.net.URL

class DailyDropNewsWorker(
    context: Context,
    params: WorkerParameters,
) : CoroutineWorker(context, params) {

    override suspend fun doWork(): Result = withContext(Dispatchers.IO) {
        try {
            val prefs = applicationContext.getSharedPreferences(
                "FlutterSharedPreferences",
                Context.MODE_PRIVATE,
            )
            val enabled = prefs.getBoolean("flutter.dd_notifications_enabled", true)
            if (!enabled) return@withContext Result.success()

            val endpoint =
                "$SUPABASE_URL/rest/v1/drops?status=eq.published" +
                    "&select=id,title,source,published_at,created_at" +
                    "&order=published_at.desc.nullslast,created_at.desc&limit=1"

            val conn = (URL(endpoint).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 10_000
                readTimeout = 10_000
                setRequestProperty("apikey", SUPABASE_ANON_KEY)
                setRequestProperty("Authorization", "Bearer $SUPABASE_ANON_KEY")
            }

            if (conn.responseCode != 200) {
                conn.disconnect()
                return@withContext Result.success()
            }

            val body = conn.inputStream.bufferedReader().use { it.readText() }
            conn.disconnect()

            val items = JSONArray(body)
            if (items.length() == 0) return@withContext Result.success()

            val latest = items.getJSONObject(0)
            val id = latest.optString("id", "")
            val title = latest.optString("title", "")
            val source = latest.optString("source", "tech").uppercase()
            val ts = latest.optString("published_at", "").ifEmpty {
                latest.optString("created_at", "")
            }
            if (id.isEmpty() || title.isEmpty()) return@withContext Result.success()

            val lastId = prefs.getString("flutter.dd_last_notified_drop_id", null)
            val lastTs = prefs.getString("flutter.dd_last_notified_drop_at", null)

            if (lastId == null && lastTs == null) {
                prefs.edit()
                    .putString("flutter.dd_last_notified_drop_id", id)
                    .putString("flutter.dd_last_notified_drop_at", ts)
                    .apply()
                return@withContext Result.success()
            }

            if (id == lastId || (lastTs != null && ts.isNotEmpty() && ts <= lastTs)) {
                return@withContext Result.success()
            }

            showNotification(id, "New Drop · $source", title)

            prefs.edit()
                .putString("flutter.dd_last_notified_drop_id", id)
                .putString("flutter.dd_last_notified_drop_at", ts)
                .apply()
        } catch (_: Exception) {
            // Silently retry on next periodic schedule
        }
        Result.success()
    }

    private fun showNotification(dropId: String, title: String, body: String) {
        val manager = applicationContext.getSystemService(Context.NOTIFICATION_SERVICE)
            as NotificationManager

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "New Tech Drops",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Alerts when a new AI or tech story is published."
            }
            manager.createNotificationChannel(channel)
        }

        val launchIntent = Intent(applicationContext, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            applicationContext,
            dropId.hashCode(),
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val notification = NotificationCompat.Builder(applicationContext, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        manager.notify(dropId.hashCode() and 0x7fffffff, notification)
    }

    companion object {
        const val CHANNEL_ID = "daily_drop_new_stories"
        const val UNIQUE_WORK_NAME = "daily_drop_check_new_news"
        private const val SUPABASE_URL = "https://hhtkqbysentsfaellzet.supabase.co"
        private const val SUPABASE_ANON_KEY =
            "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImhodGtxYnlzZW50c2ZhZWxsemV0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYzNTQ5ODMsImV4cCI6MjExMTkzMDk4M30.dTCw5QjR9wUyPtMIsnZpEHPBmWK-SM2vljGsV7pNrQw"
    }
}

