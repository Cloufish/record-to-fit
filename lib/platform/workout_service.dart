import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'notifications.dart';

/// Keeps the process alive during a workout via an ongoing notification.
abstract class WorkoutService {
  Future<void> start(String title);
  Future<void> update(String text);
  Future<void> stop();
}

class ForegroundWorkoutService implements WorkoutService {
  static const _title = 'Workout in progress';
  bool _configured = false;

  void _configure() {
    if (_configured) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'workout_service',
        channelName: 'Workout in progress',
        channelDescription: 'Shown while a workout is active',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowAutoRestart: false,
      ),
    );
    _configured = true;
  }

  @override
  Future<void> start(String title) async {
    _configure();
    if (await FlutterForegroundTask.isRunningService) {
      await update(title);
      return;
    }
    await FlutterForegroundTask.startService(
      serviceId: workoutServiceNotificationId,
      serviceTypes: [ForegroundServiceTypes.specialUse],
      notificationTitle: _title,
      notificationText: title,
    );
  }

  @override
  Future<void> update(String text) async {
    if (!await FlutterForegroundTask.isRunningService) return;
    await FlutterForegroundTask.updateService(
      notificationTitle: _title,
      notificationText: text,
    );
  }

  @override
  Future<void> stop() async {
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }
}

final workoutServiceProvider = Provider<WorkoutService>(
  (ref) => ForegroundWorkoutService(),
);
