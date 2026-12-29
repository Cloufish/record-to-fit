package dev.recordtofit.record_to_fit

import android.Manifest
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Posts the workout notification (id 500, channel `workout_service`) with a big
 * system-ticking timer. The foreground service itself is started by
 * flutter_local_notifications; this only replaces its notification.
 */
class WorkoutNotificationChannel(private val context: Context) {
    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "update") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                update(
                    mode = call.argument<String>("mode") ?: "static",
                    targetEpochMs = call.argument<Number>("targetEpochMs")?.toLong(),
                    bigText = call.argument<String>("bigText"),
                    title = call.argument<String>("title") ?: "",
                    line = call.argument<String>("line") ?: "",
                )
                result.success(null)
            } catch (e: Exception) {
                result.error("notify_failed", e.message, null)
            }
        }
    }

    private fun update(mode: String, targetEpochMs: Long?, bigText: String?, title: String, line: String) {
        val small = RemoteViews(context.packageName, R.layout.notification_workout_small)
        val big = RemoteViews(context.packageName, R.layout.notification_workout_big)
        for (views in listOf(small, big)) {
            views.setTextViewText(R.id.line, line)
            if (mode == "static" || targetEpochMs == null) {
                views.setViewVisibility(R.id.timer, View.GONE)
                views.setViewVisibility(R.id.timer_static, View.VISIBLE)
                views.setTextViewText(R.id.timer_static, bigText ?: "")
            } else {
                views.setViewVisibility(R.id.timer_static, View.GONE)
                views.setViewVisibility(R.id.timer, View.VISIBLE)
                // The chronometer runs on the elapsed-realtime clock.
                val base = SystemClock.elapsedRealtime() + (targetEpochMs - System.currentTimeMillis())
                views.setChronometerCountDown(R.id.timer, mode == "countdown")
                views.setChronometer(R.id.timer, base, null, true)
            }
        }

        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_logo)
            .setContentTitle(title)
            .setContentText(line)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setCustomContentView(small)
            .setCustomBigContentView(big)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(open)
            .build()

        if (ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, notification)
        }
    }

    private companion object {
        const val CHANNEL = "record_to_fit/workout_notification"
        const val CHANNEL_ID = "workout_service"
        const val NOTIFICATION_ID = 500
    }
}
