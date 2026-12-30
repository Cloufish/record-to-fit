package dev.recordtofit.record_to_fit

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Battery optimisation status and its settings page. Neither needs a
 * permission; Google Play restricts the direct exemption prompt, which does.
 */
class BatterySettingsChannel(private val activity: Activity) {
    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "record_to_fit/battery")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isUnrestricted" -> {
                        val pm = activity.getSystemService(Context.POWER_SERVICE)
                            as PowerManager
                        result.success(
                            pm.isIgnoringBatteryOptimizations(activity.packageName)
                        )
                    }
                    "openSettings" -> {
                        openSettings()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun openSettings() {
        // The list of apps and their optimisation first, then this app's page.
        val candidates = listOf(
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", activity.packageName, null),
            ),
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
