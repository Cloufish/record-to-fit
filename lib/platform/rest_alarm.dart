import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/providers.dart';
import 'notifications.dart';

/// Schedules the "rest over" alarm. Faked in tests.
abstract class RestAlarmScheduler {
  Future<void> scheduleAt(DateTime at, {required String exerciseName});

  /// Cancels the pending alarm (and removes its notification if shown).
  Future<void> cancel();

  /// Removes a still-displayed "Rest over" notification so the next one pops
  /// up fresh. Call it BEFORE scheduling the next alarm: it also drops any
  /// alarm pending under the same id.
  Future<void> clearShown();
}

/// Old single channel (alarm audio usage, always loud); deleted on startup.
const legacyRestChannelId = 'rest_timer';

/// Vibrates only. The default.
const restSilentChannelId = 'rest_timer_silent';

/// Vibrates and plays the default notification sound. Notification audio
/// attributes (not alarm) so the sound follows headphones when connected.
/// The `_v2` suffix: a channel's sound settings cannot change once created.
const restSoundChannelId = 'rest_timer_sound_v2';

const _restChannelName = 'Rest timer';
const _restChannelDescription = 'Alert when a rest period is over';

const restSilentChannel = AndroidNotificationChannel(
  restSilentChannelId,
  _restChannelName,
  description: _restChannelDescription,
  importance: Importance.max,
  playSound: false,
  enableVibration: true,
);

const restSoundChannel = AndroidNotificationChannel(
  restSoundChannelId,
  'Rest timer (sound)',
  description: _restChannelDescription,
  importance: Importance.max,
  playSound: true,
  enableVibration: true,
  audioAttributesUsage: AudioAttributesUsage.notificationEvent,
);

AndroidNotificationChannel restChannelFor({required bool sound}) =>
    sound ? restSoundChannel : restSilentChannel;

/// Alarm-clock scheduling is exempt from Doze/standby deferral, so the alarm
/// fires on time (and the system shows an alarm icon while it is pending).
const restScheduleMode = AndroidScheduleMode.alarmClock;

/// "Rest over" removes itself after two minutes so a stale one never sits in
/// the shade.
const restNotificationTimeoutMs = 120000;

AndroidNotificationDetails restNotificationDetails({required bool sound}) {
  final channel = restChannelFor(sound: sound);
  return AndroidNotificationDetails(
    channel.id,
    channel.name,
    channelDescription: channel.description,
    importance: Importance.max,
    priority: Priority.max,
    playSound: sound,
    enableVibration: true,
    audioAttributesUsage: channel.audioAttributesUsage,
    category: AndroidNotificationCategory.alarm,
    timeoutAfter: restNotificationTimeoutMs,
  );
}

/// Removes the pre-sound-setting channel. Best effort; call once at startup.
Future<void> deleteLegacyRestChannel() async {
  final android = await androidNotifications();
  await android?.deleteNotificationChannel(channelId: legacyRestChannelId);
}

/// Schedules an alert-style notification for the moment [at].
Future<void> _scheduleAlarm({
  required int id,
  required DateTime at,
  required String title,
  required String body,
  required Future<bool> Function() soundEnabled,
}) async {
  var sound = false;
  try {
    sound = await soundEnabled();
  } catch (_) {}
  await createNotificationChannel(restChannelFor(sound: sound));
  final now = tz.TZDateTime.now(tz.local);
  var when = tz.TZDateTime.from(at, tz.local);
  if (!when.isAfter(now)) when = now.add(const Duration(seconds: 1));
  await notificationsPlugin.zonedSchedule(
    id: id,
    title: title,
    body: body,
    scheduledDate: when,
    notificationDetails: NotificationDetails(
      android: restNotificationDetails(sound: sound),
    ),
    androidScheduleMode: restScheduleMode,
  );
}

class NotificationRestAlarm implements RestAlarmScheduler {
  NotificationRestAlarm({Future<bool> Function()? soundEnabled})
    : _soundEnabled = soundEnabled ?? (() async => false);

  final Future<bool> Function() _soundEnabled;

  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) =>
      _scheduleAlarm(
        id: restAlarmNotificationId,
        at: at,
        title: 'Rest over',
        body: 'Next: $exerciseName',
        soundEnabled: _soundEnabled,
      );

  /// Cancels only the rest alarm's own notification.
  @override
  Future<void> cancel() async {
    await ensureNotificationsInitialised();
    await notificationsPlugin.cancel(id: restAlarmNotificationId);
  }

  @override
  Future<void> clearShown() => cancel();
}

final restAlarmProvider = Provider<RestAlarmScheduler>(
  (ref) => NotificationRestAlarm(
    soundEnabled: () => ref.read(settingsRepoProvider).restSoundEnabled(),
  ),
);

/// Schedules the alarm for the end of a timed set, which only matters while
/// the screen is off or another app is open. It has its own notification, so
/// starting the rest that follows does not silence it. Faked in tests.
abstract class SetAlarmScheduler {
  Future<void> scheduleAt(DateTime at, {required String exerciseName});

  /// Cancels the pending alarm (and removes its notification if shown).
  Future<void> cancel();
}

class NotificationSetAlarm implements SetAlarmScheduler {
  NotificationSetAlarm({required this._soundEnabled});

  final Future<bool> Function() _soundEnabled;

  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) =>
      _scheduleAlarm(
        id: setAlarmNotificationId,
        at: at,
        title: 'Time is up',
        body: exerciseName,
        soundEnabled: _soundEnabled,
      );

  @override
  Future<void> cancel() async {
    await ensureNotificationsInitialised();
    await notificationsPlugin.cancel(id: setAlarmNotificationId);
  }
}

final setAlarmProvider = Provider<SetAlarmScheduler>(
  (ref) => NotificationSetAlarm(
    soundEnabled: () => ref.read(settingsRepoProvider).restSoundEnabled(),
  ),
);
