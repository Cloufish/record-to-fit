import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'notifications.dart';

/// What the ongoing workout notification should say.
sealed class WorkoutNotice {
  const WorkoutNotice();
}

/// A rest running until [endsAt]; [nextLabel] names the set that follows,
/// e.g. "Bench Press · set 3 of 4" (or just the name for an ad-hoc exercise).
class RestCountdown extends WorkoutNotice {
  const RestCountdown({required this.endsAt, required this.nextLabel});
  final DateTime endsAt;
  final String nextLabel;
}

/// A paused rest with [remaining] left (shown as static text).
class RestPaused extends WorkoutNotice {
  const RestPaused({required this.remaining, required this.nextLabel});
  final Duration remaining;
  final String nextLabel;
}

/// Between sets: the workout clock counting up from [startedAt]; [label] is
/// the current set, e.g. "Bench Press · set 2 of 4".
class WorkoutClock extends WorkoutNotice {
  const WorkoutClock({required this.startedAt, required this.label});
  final DateTime startedAt;
  final String label;
}

/// The notification text and chronometer settings for a [WorkoutNotice].
class NotificationContent {
  const NotificationContent({
    required this.title,
    required this.body,
    this.usesChronometer = false,
    this.countDown = false,
    this.whenEpochMs,
  });

  final String title;
  final String body;
  final bool usesChronometer;
  final bool countDown;

  /// Chronometer base (and the shown time) in epoch milliseconds.
  final int? whenEpochMs;

  @override
  bool operator ==(Object other) =>
      other is NotificationContent &&
      other.title == title &&
      other.body == body &&
      other.usesChronometer == usesChronometer &&
      other.countDown == countDown &&
      other.whenEpochMs == whenEpochMs;

  @override
  int get hashCode =>
      Object.hash(title, body, usesChronometer, countDown, whenEpochMs);
}

String _minutesSeconds(Duration d) {
  final s = d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

NotificationContent contentFor(WorkoutNotice n) => switch (n) {
  RestCountdown() => NotificationContent(
    title: 'Rest',
    body: 'Next: ${n.nextLabel}',
    usesChronometer: true,
    countDown: true,
    whenEpochMs: n.endsAt.millisecondsSinceEpoch,
  ),
  RestPaused() => NotificationContent(
    title: 'Rest',
    body: 'Rest paused · ${_minutesSeconds(n.remaining)} left',
  ),
  WorkoutClock() => NotificationContent(
    title: 'Workout in progress',
    body: n.label,
    usesChronometer: true,
    whenEpochMs: n.startedAt.millisecondsSinceEpoch,
  ),
};

/// Keeps the process alive during a workout via an ongoing notification.
abstract class WorkoutService {
  /// Shows [notice]; the first call starts the foreground service.
  Future<void> show(WorkoutNotice notice);
  Future<void> stop();
}

/// The platform calls behind [LocalNotificationsWorkoutService]. Faked in tests.
abstract class WorkoutNotificationPort {
  /// Starts the foreground service with the notification. Android refuses
  /// this from the background, so it is only used for the first notice.
  Future<void> startForeground(NotificationContent content);

  /// Replaces the notification of the running service (allowed from the
  /// background).
  Future<void> update(NotificationContent content);

  Future<void> stopForeground();
}

class PluginWorkoutNotificationPort implements WorkoutNotificationPort {
  static const channelId = 'workout_service';

  AndroidNotificationDetails _details(NotificationContent c) =>
      AndroidNotificationDetails(
        channelId,
        'Workout in progress',
        channelDescription: 'Shown while a workout is active',
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        onlyAlertOnce: true,
        showWhen: c.usesChronometer,
        when: c.whenEpochMs,
        usesChronometer: c.usesChronometer,
        chronometerCountDown: c.countDown,
      );

  @override
  Future<void> startForeground(NotificationContent c) async {
    final android = await androidNotifications();
    await android?.startForegroundService(
      id: workoutServiceNotificationId,
      title: c.title,
      body: c.body,
      payload: openWorkoutPayload,
      startType: AndroidServiceStartType.startNotSticky,
      foregroundServiceTypes: {
        AndroidServiceForegroundType.foregroundServiceTypeSpecialUse,
      },
      notificationDetails: _details(c),
    );
  }

  @override
  Future<void> update(NotificationContent c) async {
    final android = await androidNotifications();
    await android?.show(
      id: workoutServiceNotificationId,
      title: c.title,
      body: c.body,
      payload: openWorkoutPayload,
      notificationDetails: _details(c),
    );
  }

  @override
  Future<void> stopForeground() async {
    final android = await androidNotifications();
    await android?.stopForegroundService();
  }
}

/// Foreground service of `flutter_local_notifications`, whose notification
/// supports the system chronometer (so it ticks while the app is frozen).
/// The first notice starts the service (while the app is in the foreground);
/// later ones just replace the notification.
class LocalNotificationsWorkoutService implements WorkoutService {
  LocalNotificationsWorkoutService({
    WorkoutNotificationPort? port,
    this.resendDelay = const Duration(milliseconds: 500),
  }) : _port = port ?? PluginWorkoutNotificationPort();

  final WorkoutNotificationPort _port;

  /// The service posts its first notification a moment after the start call
  /// returns, which would overwrite an update landing in between; the latest
  /// content is therefore sent once more after this delay.
  final Duration resendDelay;
  bool _running = false;
  NotificationContent? _latest;
  Timer? _resend;

  @override
  Future<void> show(WorkoutNotice notice) async {
    final content = contentFor(notice);
    _latest = content;
    if (_running) {
      await _port.update(content);
    } else {
      await _port.startForeground(content);
      _running = true;
      _resend?.cancel();
      _resend = Timer(resendDelay, _resendLatest);
    }
  }

  void _resendLatest() {
    final latest = _latest;
    if (!_running || latest == null) return;
    // Best effort; the next change sends it again.
    _port.update(latest).catchError((_) {});
  }

  @override
  Future<void> stop() async {
    _resend?.cancel();
    _running = false;
    await _port.stopForeground();
  }
}

final workoutServiceProvider = Provider<WorkoutService>(
  (ref) => LocalNotificationsWorkoutService(),
);
