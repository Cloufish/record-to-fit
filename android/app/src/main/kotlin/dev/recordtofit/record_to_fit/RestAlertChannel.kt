package dev.recordtofit.record_to_fit

import android.app.KeyguardManager
import android.content.Context
import android.media.AudioAttributes
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * In-app rest-end alert: always vibrates; plays the default notification sound
 * for a few seconds only when the "sound" argument is true. The sound uses
 * notification-event audio attributes so it follows connected headphones.
 * Skipped while the keyguard is locked (the notification buzzes then).
 */
class RestAlertChannel(private val context: Context) {
    private val handler = Handler(Looper.getMainLooper())
    private var ringtone: Ringtone? = null

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "restEndAlert") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                alert(call.argument<Boolean>("sound") == true)
                result.success(null)
            } catch (e: Throwable) {
                result.error("alert_failed", e.message, null)
            }
        }
    }

    private fun alert(sound: Boolean) {
        val keyguard = context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (keyguard.isKeyguardLocked) return
        vibrate()
        if (sound) playSound()
    }

    private fun vibrate() {
        val vibrator: Vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        if (!vibrator.hasVibrator()) return
        val effect = VibrationEffect.createWaveform(PATTERN, -1)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            vibrator.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(
                effect,
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
        }
    }

    private fun playSound() {
        ringtone?.stop()
        val tone = listOf(
            RingtoneManager.TYPE_NOTIFICATION,
            RingtoneManager.TYPE_ALARM,
            RingtoneManager.TYPE_RINGTONE,
        ).firstNotNullOfOrNull { type ->
            RingtoneManager.getDefaultUri(type)?.let { RingtoneManager.getRingtone(context, it) }
        } ?: return
        tone.audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) tone.isLooping = false
        tone.play()
        ringtone = tone
        handler.removeCallbacksAndMessages(null)
        handler.postDelayed({ tone.stop() }, MAX_SOUND_MS)
    }

    private companion object {
        const val CHANNEL = "record_to_fit/rest_alert"
        const val MAX_SOUND_MS = 3000L
        val PATTERN = longArrayOf(0, 400, 200, 400, 200, 600)
    }
}
