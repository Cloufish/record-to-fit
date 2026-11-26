import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';

void main() {
  test('rest alarm is scheduled as an alarm clock (never deferred)', () {
    expect(restScheduleMode, AndroidScheduleMode.alarmClock);
  });

  test('the Rest over notification is loud, alarm-like and self-expiring', () {
    final d = restNotificationDetails();
    expect(d.channelId, restChannelId);
    expect(d.importance, Importance.max);
    expect(d.priority, Priority.max);
    expect(d.category, AndroidNotificationCategory.alarm);
    expect(d.audioAttributesUsage, AudioAttributesUsage.alarm);
    expect(d.enableVibration, isTrue);
    expect(d.timeoutAfter, 120000);
  });
}
