import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Reserved notification ids (never `cancelAll()`):
///   1         rest alarm
///   2         timed set alarm
///   500       workout foreground service
///   1000-1999 workout reminders
///
/// Id reserved for the rest alarm.
const restAlarmNotificationId = 1;

/// Id reserved for the alarm at the end of a timed set.
const setAlarmNotificationId = 2;

/// Id of the workout foreground-service notification. The plugin default
/// (1000) would collide with the reminder range.
const workoutServiceNotificationId = 500;

/// Reminder notifications use ids in `[reminderIdStart, reminderIdEnd)`.
const reminderIdStart = 1000;
const reminderIdEnd = 2000;

const reminderChannelId = 'workout_reminders';

/// Tap payload that opens the app on the Workout tab.
const openWorkoutPayload = 'open:workout';

/// The single shared plugin instance used for every local notification.
final FlutterLocalNotificationsPlugin notificationsPlugin =
    FlutterLocalNotificationsPlugin();

final StreamController<String> _taps = StreamController<String>.broadcast();

/// Payloads of notifications tapped while the app is running.
Stream<String> get notificationTaps => _taps.stream;

Future<void>? _init;

/// Initialises timezone data (local zone for `zonedSchedule`) and the plugin.
/// Safe to call repeatedly; initialisation runs once on success, and is retried
/// by the next call after a failure.
Future<void> ensureNotificationsInitialised() async {
  final running = _init ??= _initialise();
  try {
    await running;
  } catch (_) {
    if (identical(_init, running)) _init = null;
    rethrow;
  }
}

/// Points `tz.local` at the device zone and returns its name; falls back to
/// UTC if the lookup fails (a wrong zone only shifts reminders, whereas a
/// failed init would lose them all).
Future<String> setLocalZoneOrUtc() async {
  try {
    final zone = (await FlutterTimezone.getLocalTimezone()).identifier;
    tz.setLocalLocation(tz.getLocation(zone));
    return zone;
  } catch (_) {
    tz.setLocalLocation(tz.UTC);
    return 'UTC';
  }
}

Future<void> _initialise() async {
  tzdata.initializeTimeZones();
  await setLocalZoneOrUtc();
  await notificationsPlugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_logo'),
    ),
    onDidReceiveNotificationResponse: (response) {
      final payload = response.payload;
      if (payload != null) _taps.add(payload);
    },
  );
}

/// Payload of the notification that launched the app, if one did.
Future<String?> launchNotificationPayload() async {
  await ensureNotificationsInitialised();
  final details = await notificationsPlugin.getNotificationAppLaunchDetails();
  if (details?.didNotificationLaunchApp != true) return null;
  return details?.notificationResponse?.payload;
}

/// Creates (or updates) an Android notification channel.
Future<void> createNotificationChannel(
  AndroidNotificationChannel channel,
) async {
  final android = await androidNotifications();
  await android?.createNotificationChannel(channel);
}

/// Android-specific plugin implementation (permissions, exact alarms, channels).
Future<AndroidFlutterLocalNotificationsPlugin?> androidNotifications() async {
  await ensureNotificationsInitialised();
  return notificationsPlugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
}

/// What the reminder scheduler needs from the platform. Faked in tests.
abstract class NotificationsPort {
  Future<List<int>> pendingIds();
  Future<void> cancel(int id);
  Future<void> schedule(
    int id,
    DateTime at,
    String title,
    String body, {
    required String channelId,
    required bool exact,
    String? payload,
  });
  Future<bool> canScheduleExact();

  /// The device's current timezone name; also points `tz.local` at it.
  Future<String> localTimezone();
}

const _reminderChannel = AndroidNotificationChannel(
  reminderChannelId,
  'Workout reminders',
  description: 'Reminders on planned workout days',
  importance: Importance.defaultImportance,
);

class PluginNotificationsPort implements NotificationsPort {
  @override
  Future<List<int>> pendingIds() async {
    await ensureNotificationsInitialised();
    return [
      for (final r in await notificationsPlugin.pendingNotificationRequests())
        r.id,
    ];
  }

  @override
  Future<void> cancel(int id) async {
    await ensureNotificationsInitialised();
    await notificationsPlugin.cancel(id: id);
  }

  @override
  Future<void> schedule(
    int id,
    DateTime at,
    String title,
    String body, {
    required String channelId,
    required bool exact,
    String? payload,
  }) async {
    await createNotificationChannel(_reminderChannel);
    await notificationsPlugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          reminderChannelId,
          'Workout reminders',
          channelDescription: 'Reminders on planned workout days',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  @override
  Future<bool> canScheduleExact() async {
    final android = await androidNotifications();
    return await android?.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<String> localTimezone() async {
    await ensureNotificationsInitialised();
    return setLocalZoneOrUtc();
  }
}
