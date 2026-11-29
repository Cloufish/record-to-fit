import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';

/// Vibrates (and, when the user enabled it, plays a short sound) when a rest
/// ends while the app is open and the phone is unlocked. Faked in tests.
abstract class RestEndAlert {
  Future<void> fire();
}

class ChannelRestEndAlert implements RestEndAlert {
  ChannelRestEndAlert({Future<bool> Function()? soundEnabled})
    : _soundEnabled = soundEnabled ?? (() async => false);

  static const _channel = MethodChannel('record_to_fit/rest_alert');

  final Future<bool> Function() _soundEnabled;

  /// Best effort: a failing buzz must never break the workout screen. If the
  /// setting cannot be read the alert stays silent but still vibrates.
  @override
  Future<void> fire() async {
    var sound = false;
    try {
      sound = await _soundEnabled();
    } catch (_) {}
    try {
      await _channel.invokeMethod<void>('restEndAlert', {'sound': sound});
    } catch (_) {}
  }
}

final restEndAlertProvider = Provider<RestEndAlert>(
  (ref) => ChannelRestEndAlert(
    soundEnabled: () => ref.read(settingsRepoProvider).restSoundEnabled(),
  ),
);
