package dev.recordtofit.record_to_fit

import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Screen pinning for the workout lock. */
class LockTaskChannel(private val activity: Activity) {
    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "record_to_fit/lock_task")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        activity.startLockTask()
                        result.success(null)
                    }
                    "stop" -> {
                        try {
                            activity.stopLockTask()
                        } catch (_: IllegalStateException) {
                            // Not pinned.
                        }
                        result.success(null)
                    }
                    "isLocked" -> {
                        val am = activity.getSystemService(Context.ACTIVITY_SERVICE)
                            as ActivityManager
                        result.success(
                            am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
                        )
                    }
                    "openPinningSettings" -> {
                        openPinningSettings()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun openPinningSettings() {
        // Security settings first (where ColorOS and stock Android keep App
        // pinning), then the main settings page.
        val candidates = listOf(
            Intent(Settings.ACTION_SECURITY_SETTINGS),
            Intent(Settings.ACTION_SETTINGS),
        )
        for (intent in candidates) {
            try {
                activity.startActivity(intent)
                return
            } catch (_: Exception) {
                // Try the next page.
            }
        }
    }
}
