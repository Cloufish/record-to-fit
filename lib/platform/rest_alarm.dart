import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import 'notifications.dart';

/// Schedules the "rest over" alarm. Faked in tests.
abstract class RestAlarmScheduler {
  Future<void> scheduleAt(DateTime at, {required String exerciseName});
  Future<void> cancel();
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
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          restChannelId,
          'Rest timer',
          channelDescription: 'Alarm when a rest period is over',
          importance: Importance.max,
          priority: Priority.max,
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          category: AndroidNotificationCategory.alarm,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  /// Cancels only the rest alarm's own notification.
  @override
  Future<void> cancel() async {
    await ensureNotificationsInitialised();
    await notificationsPlugin.cancel(id: restAlarmNotificationId);
  }
}

final restAlarmProvider = Provider<RestAlarmScheduler>(
  (ref) => NotificationRestAlarm(),
);
