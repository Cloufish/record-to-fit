import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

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

const restChannelId = 'rest_timer';

const _restChannel = AndroidNotificationChannel(
  restChannelId,
  'Rest timer',
  description: 'Alarm when a rest period is over',
  importance: Importance.max,
  enableVibration: true,
  audioAttributesUsage: AudioAttributesUsage.alarm,
);

/// Alarm-clock scheduling is exempt from Doze/standby deferral, so the alarm
/// fires on time (and the system shows an alarm icon while it is pending).
const restScheduleMode = AndroidScheduleMode.alarmClock;

/// "Rest over" removes itself after two minutes so a stale one never sits in
/// the shade.
const restNotificationTimeoutMs = 120000;

AndroidNotificationDetails restNotificationDetails() =>
    const AndroidNotificationDetails(
      restChannelId,
      'Rest timer',
      channelDescription: 'Alarm when a rest period is over',
      importance: Importance.max,
      priority: Priority.max,
      enableVibration: true,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      category: AndroidNotificationCategory.alarm,
      timeoutAfter: restNotificationTimeoutMs,
    );

class NotificationRestAlarm implements RestAlarmScheduler {
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async {
    await createNotificationChannel(_restChannel);
    final now = tz.TZDateTime.now(tz.local);
    var when = tz.TZDateTime.from(at, tz.local);
    if (!when.isAfter(now)) when = now.add(const Duration(seconds: 1));
    await notificationsPlugin.zonedSchedule(
      id: restAlarmNotificationId,
      title: 'Rest over',
      body: 'Next: $exerciseName',
      scheduledDate: when,
      notificationDetails: NotificationDetails(
        android: restNotificationDetails(),
      ),
      androidScheduleMode: restScheduleMode,
    );
  }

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
  (ref) => NotificationRestAlarm(),
);
