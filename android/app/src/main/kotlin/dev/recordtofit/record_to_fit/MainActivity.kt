package dev.recordtofit.record_to_fit

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

// FlutterFragmentActivity: local_auth's biometric prompt needs a FragmentActivity.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        WorkoutNotificationChannel(applicationContext).register(flutterEngine)
        RestAlertChannel(applicationContext).register(flutterEngine)
        LockTaskChannel(this).register(flutterEngine)
        BatterySettingsChannel(this).register(flutterEngine)
    }
}
