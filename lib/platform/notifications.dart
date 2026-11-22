import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Notification id reserved for the rest alarm. Other features must use
/// different ids and must never `cancelAll()`.
const restAlarmNotificationId = 1;

/// The single shared plugin instance used for every local notification.
final FlutterLocalNotificationsPlugin notificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void>? _init;

/// Initialises timezone data (local zone for `zonedSchedule`) and the plugin.
/// Safe to call repeatedly; initialisation runs once.
Future<void> ensureNotificationsInitialised() => _init ??= _initialise();

Future<void> _initialise() async {
  tzdata.initializeTimeZones();
  final zone = (await FlutterTimezone.getLocalTimezone()).identifier;
  tz.setLocalLocation(tz.getLocation(zone));
  await notificationsPlugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );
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
