import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/rest_end_alert.dart';
import 'package:record_to_fit/ui/workout/rest_controller.dart';

class FakeAlarm implements RestAlarmScheduler {
  final calls = <String>[];
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async =>
      calls.add('schedule ${at.toIso8601String()} $exerciseName');
  @override
  Future<void> cancel() async => calls.add('cancel');
  @override
  Future<void> clearShown() async => calls.add('clearShown');
}

class FakeAlert implements RestEndAlert {
  var fired = 0;
  @override
  Future<void> fire() async => fired++;
}

void main() {
  late FakeAlert alert;
  late FakeAlarm alarm;
  late DateTime now;
  late ProviderContainer c;
  late AppDatabase db;

  setUp(() {
    alarm = FakeAlarm();
    alert = FakeAlert();
    db = AppDatabase.forTesting();
    now = DateTime(2026, 11, 22, 10);
    c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        restAlarmProvider.overrideWithValue(alarm),
        restEndAlertProvider.overrideWithValue(alert),
        workoutClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
    addTearDown(db.close);
  });

  String at(int s) =>
      'schedule ${now.add(Duration(seconds: s)).toIso8601String()}';

  test('start schedules at endsAt', () async {
    final r = c.read(restControllerProvider.notifier);
    await r.start(const Duration(seconds: 60), exerciseName: 'Bench');
    expect(alarm.calls, ['clearShown', '${at(60)} Bench']);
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
    expect(alarm.calls, ['cancel', 'clearShown']);
    expect(c.read(restControllerProvider).isActive, isFalse);
    expect(r.remaining, Duration.zero);
  });
  ProviderContainer fresh() {
    final next = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        restAlarmProvider.overrideWithValue(alarm),
        restEndAlertProvider.overrideWithValue(alert),
        workoutClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(next.dispose);
    return next;
  }

  Future<String?> saved() => c.read(settingsRepoProvider).restCurrent();

  test('isResting follows the wall clock', () async {
    final r = c.read(restControllerProvider.notifier);
    await r.start(const Duration(seconds: 60), exerciseName: 'Bench');
    final s = c.read(restControllerProvider);
    expect(s.isResting(now), isTrue);
    expect(s.isResting(now.add(const Duration(seconds: 59))), isTrue);
    expect(s.isResting(now.add(const Duration(seconds: 60))), isFalse);
    await r.pause();
    expect(
      c
          .read(restControllerProvider)
          .isResting(now.add(const Duration(hours: 1))),
      isTrue,
    );
    expect(const RestState().isResting(now), isFalse);
  });

  test('expireIfDue ends a passed rest without touching the alarm', () async {
    final r = c.read(restControllerProvider.notifier);
    await r.start(
      const Duration(seconds: 60),
      exerciseName: 'Bench',
      workoutId: 7,
    );
    alarm.calls.clear();
    now = now.add(const Duration(seconds: 59));
    await r.expireIfDue();
    expect(c.read(restControllerProvider).isActive, isTrue);
    now = now.add(const Duration(seconds: 1));
    await r.expireIfDue();
    expect(c.read(restControllerProvider).isActive, isFalse);
    expect(alarm.calls, isEmpty);
    expect(await saved(), isNull);
  });

  test('every change is saved and cancel clears it', () async {
    final r = c.read(restControllerProvider.notifier);
    await r.start(
      const Duration(seconds: 60),
      exerciseName: 'Bench',
      workoutId: 7,
    );
    expect(jsonDecode((await saved())!), {
      'workoutId': 7,
      'exercise': 'Bench',
      'endsAt': now.add(const Duration(seconds: 60)).toIso8601String(),
    });
    await r.addSeconds(30);
    expect(
      (jsonDecode((await saved())!) as Map)['endsAt'],
      now.add(const Duration(seconds: 90)).toIso8601String(),
    );
    await r.pause();
    expect((jsonDecode((await saved())!) as Map)['pausedRemainingMs'], 90000);
    await r.cancel();
    expect(await saved(), isNull);
  });

  test('restore brings back a running rest and re-arms the alarm', () async {
    await c
        .read(restControllerProvider.notifier)
        .start(
          const Duration(seconds: 60),
          exerciseName: 'Bench',
          workoutId: 7,
        );
    now = now.add(const Duration(seconds: 20));
    alarm.calls.clear();
    final c2 = fresh();
    await c2.read(restControllerProvider.notifier).restore(7);
    expect(
      c2.read(restControllerProvider.notifier).remaining,
      const Duration(seconds: 40),
    );
    expect(c2.read(restControllerProvider).isResting(now), isTrue);
    expect(alarm.calls, [
      'schedule ${now.add(const Duration(seconds: 40)).toIso8601String()} Bench',
    ]);
  });

  test('restore keeps a paused rest paused without an alarm', () async {
    final r = c.read(restControllerProvider.notifier);
    await r.start(
      const Duration(seconds: 60),
      exerciseName: 'Bench',
      workoutId: 7,
    );
    now = now.add(const Duration(seconds: 15));
    await r.pause();
    now = now.add(const Duration(hours: 1));
    alarm.calls.clear();
    final c2 = fresh();
    await c2.read(restControllerProvider.notifier).restore(7);
    expect(c2.read(restControllerProvider).isPaused, isTrue);
    expect(
      c2.read(restControllerProvider.notifier).remaining,
      const Duration(seconds: 45),
    );
    expect(alarm.calls, isEmpty);
  });

  test('restore drops a rest that already ended', () async {
    await c
        .read(restControllerProvider.notifier)
        .start(
          const Duration(seconds: 60),
          exerciseName: 'Bench',
          workoutId: 7,
        );
    now = now.add(const Duration(seconds: 61));
    alarm.calls.clear();
    final c2 = fresh();
    await c2.read(restControllerProvider.notifier).restore(7);
    expect(c2.read(restControllerProvider).isActive, isFalse);
    expect(alarm.calls, isEmpty);
    expect(await saved(), isNull);
  });

  test('restore ignores a rest saved for another workout', () async {
    await c
        .read(restControllerProvider.notifier)
        .start(
          const Duration(seconds: 60),
          exerciseName: 'Bench',
          workoutId: 7,
        );
    alarm.calls.clear();
    final c2 = fresh();
    await c2.read(restControllerProvider.notifier).restore(8);
    expect(c2.read(restControllerProvider).isActive, isFalse);
    expect(await saved(), isNull);
    expect(alarm.calls, ['cancel']);
  });

  group('in-app rest-end alert', () {
    Future<RestController> started() async {
      final r = c.read(restControllerProvider.notifier);
      await r.start(
        const Duration(seconds: 60),
        exerciseName: 'Bench',
        workoutId: 7,
      );
      return r;
    }

    test('fires exactly once when the rest ends, not on later ticks', () async {
      final r = await started();
      now = now.add(const Duration(seconds: 59));
      await r.expireIfDue();
      expect(alert.fired, 0);
      now = now.add(const Duration(seconds: 1));
      await r.expireIfDue();
      expect(alert.fired, 1);
      now = now.add(const Duration(seconds: 1));
      await r.expireIfDue();
      await r.expireIfDue();
      expect(alert.fired, 1);
    });

    test('fires again for the next rest', () async {
      final r = await started();
      now = now.add(const Duration(seconds: 60));
      await r.expireIfDue();
      await r.start(
        const Duration(seconds: 30),
        exerciseName: 'Bench',
        workoutId: 7,
      );
      now = now.add(const Duration(seconds: 30));
      await r.expireIfDue();
      expect(alert.fired, 2);
    });

    test('grace window: fires 10 s after the end, not 11 s', () async {
      final r = await started();
      now = now.add(const Duration(seconds: 70));
      await r.expireIfDue();
      expect(alert.fired, 1);
      await r.start(
        const Duration(seconds: 60),
        exerciseName: 'Bench',
        workoutId: 7,
      );
      now = now.add(const Duration(seconds: 71));
      await r.expireIfDue();
      expect(alert.fired, 1);
    });

    test('does not fire after Skip or while paused', () async {
      final r = await started();
      await r.pause();
      now = now.add(const Duration(minutes: 5));
      await r.expireIfDue();
      await r.resume();
      await r.cancel();
      now = now.add(const Duration(minutes: 5));
      await r.expireIfDue();
      expect(alert.fired, 0);
    });

    test(
      'does not fire for a rest that ended long ago (app resumed late)',
      () async {
        final r = await started();
        now = now.add(const Duration(minutes: 10));
        await r.expireIfDue();
        expect(alert.fired, 0);
        expect(c.read(restControllerProvider).isActive, isFalse);
      },
    );

    test('does not fire on restore of an already ended rest', () async {
      await started();
      now = now.add(const Duration(seconds: 61));
      final c2 = fresh();
      final r2 = c2.read(restControllerProvider.notifier);
      await r2.restore(7);
      await r2.expireIfDue();
      expect(alert.fired, 0);
    });
  });
}
