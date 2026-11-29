import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';

void main() {
  test('rest alarm is scheduled as an alarm clock (never deferred)', () {
    expect(restScheduleMode, AndroidScheduleMode.alarmClock);
  });

  test('the silent Rest over notification vibrates, no sound (default)', () {
    final d = restNotificationDetails(sound: false);
    expect(d.channelId, restSilentChannelId);
    expect(d.playSound, isFalse);
    expect(d.importance, Importance.max);
    expect(d.priority, Priority.max);
    expect(d.category, AndroidNotificationCategory.alarm);
    expect(d.enableVibration, isTrue);
    expect(d.timeoutAfter, 120000);
  });

  test('the sound Rest over notification uses the sound channel and '
      'headphone-friendly notification audio attributes', () {
    final d = restNotificationDetails(sound: true);
    expect(d.channelId, restSoundChannelId);
    expect(d.playSound, isTrue);
    expect(d.audioAttributesUsage, isNot(AudioAttributesUsage.alarm));
    expect(d.audioAttributesUsage, AudioAttributesUsage.notificationEvent);
    expect(d.enableVibration, isTrue);
    expect(d.timeoutAfter, 120000);
  });

  test('channels: silent has no sound, sound channel is not alarm usage', () {
    expect(restSilentChannel.playSound, isFalse);
    expect(restSilentChannel.enableVibration, isTrue);
    expect(restSilentChannel.importance, Importance.max);
    expect(restSoundChannel.playSound, isTrue);
    expect(
      restSoundChannel.audioAttributesUsage,
      AudioAttributesUsage.notificationEvent,
    );
    expect(restSoundChannel.id, 'rest_timer_sound_v2');
    expect(restSilentChannel.id, 'rest_timer_silent');
    expect(legacyRestChannelId, 'rest_timer');
  });

  test('scheduling picks the channel by the sound setting', () {
    expect(restChannelFor(sound: false).id, restSilentChannelId);
    expect(restChannelFor(sound: true).id, restSoundChannelId);
  });
}
