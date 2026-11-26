import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Vibrates and plays a short alarm sound when a rest ends while the app is
/// open and the phone is unlocked (the notification stays silent-capable but
/// is easy to miss then). Faked in tests.
abstract class RestEndAlert {
  Future<void> fire();
}

class ChannelRestEndAlert implements RestEndAlert {
  static const _channel = MethodChannel('record_to_fit/rest_alert');

  /// Best effort: a failing buzz must never break the workout screen.
  @override
  Future<void> fire() async {
    try {
      await _channel.invokeMethod<void>('restEndAlert');
    } catch (_) {}
  }
}

final restEndAlertProvider = Provider<RestEndAlert>(
  (ref) => ChannelRestEndAlert(),
);
