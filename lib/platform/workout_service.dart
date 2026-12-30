import 'dart:async';

import 'package:flutter/services.dart';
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

/// A timed set running until [endsAt]; [label] names it, e.g.
/// "Plank · set 2 of 3".
class SetCountdown extends WorkoutNotice {
  const SetCountdown({required this.endsAt, required this.label});
  final DateTime endsAt;
  final String label;
}

/// A paused timed set with [remaining] left (shown as static text).
class SetPaused extends WorkoutNotice {
  const SetPaused({required this.remaining, required this.label});
  final Duration remaining;
  final String label;
}

/// Not resting: a static "GO" with the set to do, e.g. label "Bench Press" and
/// [setText] "Set 3 of 4" (null for an ad-hoc exercise with no planned count).
class ReadyForSet extends WorkoutNotice {
  const ReadyForSet({required this.label, this.setText});
  final String label;
  final String? setText;
}

/// The notification text and chronometer settings for a [WorkoutNotice].
class NotificationContent {
  const NotificationContent({
    required this.title,
    required this.body,
    required this.line,
    this.usesChronometer = false,
    this.countDown = false,
    this.whenEpochMs,
    this.pausedTimer,
  });

  final String title;
  final String body;

  /// The normal-size line under the big timer.
  final String line;
  final bool usesChronometer;
  final bool countDown;

  /// Chronometer base (and the shown time) in epoch milliseconds.
  final int? whenEpochMs;

  /// Static big-timer text, e.g. "0:45 paused" or "GO · Set 3 of 4".
  final String? pausedTimer;

  @override
  bool operator ==(Object other) =>
      other is NotificationContent &&
      other.title == title &&
      other.body == body &&
      other.line == line &&
      other.usesChronometer == usesChronometer &&
      other.countDown == countDown &&
      other.whenEpochMs == whenEpochMs &&
      other.pausedTimer == pausedTimer;

  @override
  int get hashCode => Object.hash(
    title,
    body,
    line,
    usesChronometer,
    countDown,
    whenEpochMs,
    pausedTimer,
  );
}

String _minutesSeconds(Duration d) {
  final s = d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

NotificationContent contentFor(WorkoutNotice n) => switch (n) {
  RestCountdown() => NotificationContent(
    title: 'Rest',
    body: 'Next: ${n.nextLabel}',
    line: _restLine(n.nextLabel),
    usesChronometer: true,
    countDown: true,
    whenEpochMs: n.endsAt.millisecondsSinceEpoch,
  ),
  RestPaused() => NotificationContent(
    title: 'Rest',
    body: 'Next: ${n.nextLabel}',
    line: _restLine(n.nextLabel),
    pausedTimer: '${_minutesSeconds(n.remaining)} paused',
  ),
  SetCountdown() => NotificationContent(
    title: 'Timed set',
    body: n.label,
    line: n.label,
    usesChronometer: true,
    countDown: true,
    whenEpochMs: n.endsAt.millisecondsSinceEpoch,
  ),
  SetPaused() => NotificationContent(
    title: 'Timed set',
    body: n.label,
    line: n.label,
    pausedTimer: '${_minutesSeconds(n.remaining)} paused',
  ),
  ReadyForSet() => NotificationContent(
    title: 'Workout in progress',
    body: n.label,
    line: n.label,
    pausedTimer: n.setText == null ? 'GO' : 'GO · ${n.setText}',
  ),
};

String _restLine(String nextLabel) =>
    nextLabel.isEmpty ? 'Rest' : 'Rest · Next: $nextLabel';

/// The arguments of the native `update` call: the big timer (`mode` is
/// `countdown`, `countup` or `static`) and the normal-size line under it.
Map<String, Object?> nativePayloadFor(NotificationContent c) {
  final mode = !c.usesChronometer
      ? 'static'
      : c.countDown
      ? 'countdown'
      : 'countup';
  return {
    'mode': mode,
    'targetEpochMs': c.whenEpochMs,
    'bigText': c.pausedTimer,
    'title': c.title,
    'line': c.line,
  };
}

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
  PluginWorkoutNotificationPort({MethodChannel? channel})
    : _native = channel ?? const MethodChannel(nativeChannelName);

  static const nativeChannelName = 'record_to_fit/workout_notification';

  /// Posts the custom big-timer notification (replacing the plugin's one).
  final MethodChannel _native;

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
        visibility: NotificationVisibility.public,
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
    await _native.invokeMethod<void>('update', nativePayloadFor(c));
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
    this.lateResendDelay = const Duration(seconds: 2),
  }) : _port = port ?? PluginWorkoutNotificationPort();

  final WorkoutNotificationPort _port;

  /// The service posts its first notification a moment after the start call
  /// returns, which would overwrite an update landing in between; the latest
  /// content is therefore sent once more after this delay.
  final Duration resendDelay;

  /// A slow service start may still post its plain notification after the
  /// first re-send; the latest content is sent a final time after this.
  final Duration lateResendDelay;
  bool _running = false;
  NotificationContent? _latest;
  Timer? _resend;
  Timer? _lateResend;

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
      _lateResend?.cancel();
      _lateResend = Timer(lateResendDelay, _resendLatest);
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
    _lateResend?.cancel();
    _running = false;
    await _port.stopForeground();
  }
}

final workoutServiceProvider = Provider<WorkoutService>(
  (ref) => LocalNotificationsWorkoutService(),
);
