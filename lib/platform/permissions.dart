import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../data/providers.dart';
import '../data/settings_repo.dart';
import 'notifications.dart';

enum PermissionItem {
  notifications,
  exactAlarm,
  batteryOptimization,
  colorOsBackground,
}

/// Every item is required for the rest alarm to be reliable.
bool allRequiredGranted(Map<PermissionItem, bool> state) =>
    PermissionItem.values.every((p) => state[p] == true);

const colorOsInstructions =
    'Settings → Battery → allow background activity / auto-launch for record-to-fit';

abstract class PermissionChecker {
  Future<Map<PermissionItem, bool>> checkAll();

  /// Asks for, or opens the settings page for, [item].
  Future<void> request(PermissionItem item);

  /// Records that the owner completed the (unreadable) ColorOS step.
  Future<void> acknowledgeColorOs();
}

class AndroidPermissionChecker implements PermissionChecker {
  AndroidPermissionChecker(this._settings);

  final SettingsRepo _settings;

  @override
  Future<Map<PermissionItem, bool>> checkAll() async {
    final android = await androidNotifications();
    return {
      PermissionItem.notifications: await Permission.notification.isGranted,
      PermissionItem.exactAlarm:
          await android?.canScheduleExactNotifications() ?? false,
      PermissionItem.batteryOptimization:
          await Permission.ignoreBatteryOptimizations.isGranted,
      PermissionItem.colorOsBackground: await _settings.colorOsAck(),
    };
  }

  @override
  Future<void> request(PermissionItem item) async {
    switch (item) {
      case PermissionItem.notifications:
        await Permission.notification.request();
      case PermissionItem.exactAlarm:
        await (await androidNotifications())?.requestExactAlarmsPermission();
      case PermissionItem.batteryOptimization:
        await Permission.ignoreBatteryOptimizations.request();
      case PermissionItem.colorOsBackground:
        await openAppSettings();
    }
  }

  @override
  Future<void> acknowledgeColorOs() => _settings.setColorOsAck(true);
}

final permissionCheckerProvider = Provider<PermissionChecker>(
  (ref) => AndroidPermissionChecker(ref.watch(settingsRepoProvider)),
);
