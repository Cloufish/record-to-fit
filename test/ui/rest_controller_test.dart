import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/ui/workout/rest_controller.dart';

class FakeAlarm implements RestAlarmScheduler {
  final calls = <String>[];
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async =>
      calls.add('schedule ${at.toIso8601String()} $exerciseName');
  @override
  Future<void> cancel() async => calls.add('cancel');
}

void main() {
  late FakeAlarm alarm;
  late DateTime now;
  late ProviderContainer c;

  setUp(() {
    alarm = FakeAlarm();
    now = DateTime(2026, 11, 22, 10);
    c = ProviderContainer(
      overrides: [
        restAlarmProvider.overrideWithValue(alarm),
        workoutClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
  });

  String at(int s) =>
      'schedule ${now.add(Duration(seconds: s)).toIso8601String()}';

  test('start schedules at endsAt', () async {
    final r = c.read(restControllerProvider.notifier);
    await r.start(const Duration(seconds: 60), exerciseName: 'Bench');
    expect(alarm.calls, ['${at(60)} Bench']);
    expect(r.remaining, const Duration(seconds: 60));
  });

  test('+30s reschedules, pause cancels, resume reschedules', () async {
    final r = c.read(restControllerProvider.notifier);
    await r.start(const Duration(seconds: 60), exerciseName: 'Bench');
    alarm.calls.clear();
    await r.addSeconds(30);
    expect(alarm.calls, ['${at(90)} Bench']);
    alarm.calls.clear();
    now = now.add(const Duration(seconds: 10));
    await r.pause();
    expect(alarm.calls, ['cancel']);
    expect(c.read(restControllerProvider).isPaused, isTrue);
    alarm.calls.clear();
    now = now.add(const Duration(minutes: 1));
    await r.resume();
    expect(alarm.calls, ['${at(80)} Bench']);
    expect(c.read(restControllerProvider).isPaused, isFalse);
  });

  test('+30s while paused does not schedule', () async {
    final r = c.read(restControllerProvider.notifier);
    await r.start(const Duration(seconds: 60), exerciseName: 'Bench');
    await r.pause();
    alarm.calls.clear();
    await r.addSeconds(30);
    expect(alarm.calls, isEmpty);
    expect(r.remaining, const Duration(seconds: 90));
  });

  test('cancel cancels the alarm and clears state', () async {
    final r = c.read(restControllerProvider.notifier);
    await r.start(const Duration(seconds: 60), exerciseName: 'Bench');
    alarm.calls.clear();
    await r.cancel();
    expect(alarm.calls, ['cancel']);
    expect(c.read(restControllerProvider).isActive, isFalse);
    expect(r.remaining, Duration.zero);
  });
}
