import 'package:flutter/services.dart';

/// Android's battery optimisation setting for this app. The app may read it
/// and open the settings page, but only the owner can change it: Google Play
/// restricts the prompt that asks for the exemption directly.
class BatterySettings {
  const BatterySettings();

  static const _channel = MethodChannel('record_to_fit/battery');

  /// True when the system does not optimise (delay) this app.
  Future<bool> isUnrestricted() async =>
      await _channel.invokeMethod<bool>('isUnrestricted') ?? false;

  Future<void> open() => _channel.invokeMethod<void>('openSettings');
}
