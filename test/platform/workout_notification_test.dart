import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/prefill.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/workout_session.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/workout_service.dart';
import 'package:record_to_fit/ui/workout/rest_controller.dart';
import 'package:record_to_fit/ui/workout/workout_notice_sync.dart';

class _Alarm implements RestAlarmScheduler {
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async {}
  @override
  Future<void> cancel() async {}
  @override
  Future<void> clearShown() async {}
}

class _Port implements WorkoutNotificationPort {
  final events = <String>[];
  @override
  Future<void> startForeground(NotificationContent c) async =>
      events.add('start ${c.body}');
  @override
  Future<void> update(NotificationContent c) async =>
      events.add('update ${c.body}');
  @override
  Future<void> stopForeground() async => events.add('stop');
}

class _Service implements WorkoutService {
  final shown = <WorkoutNotice>[];
  final events = <String>[];
  var failShows = 0;
  @override
  Future<void> show(WorkoutNotice notice) async {
    if (failShows > 0) {
      failShows--;
      throw StateError('refused');
    }
    shown.add(notice);
    events.add('show');
  }

  @override
  Future<void> stop() async => events.add('stop');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('contentFor', () {
    final end = DateTime.utc(2026, 11, 26, 10, 1, 30);

    test('rest countdown: chronometer counting down to the end', () {
      final c = contentFor(
        RestCountdown(endsAt: end, nextLabel: 'Bench Press · set 3 of 4'),
      );
      expect(c.title, 'Rest');
      expect(c.body, 'Next: Bench Press · set 3 of 4');
      expect(c.usesChronometer, isTrue);
      expect(c.countDown, isTrue);
      expect(c.whenEpochMs, end.millisecondsSinceEpoch);
    });

    test('ad-hoc exercise: just the name', () {
      final c = contentFor(
        RestCountdown(endsAt: end, nextLabel: 'Bench Press'),
      );
      expect(c.body, 'Next: Bench Press');
    });

    test('paused rest: static text, no chronometer', () {
      final c = contentFor(
        const RestPaused(
          remaining: Duration(seconds: 45),
          nextLabel: 'Bench Press · set 3 of 4',
        ),
      );
      expect(c.title, 'Rest');
      expect(c.body, 'Next: Bench Press · set 3 of 4');
      expect(c.pausedTimer, '0:45 paused');
      expect(c.usesChronometer, isFalse);
      expect(c.countDown, isFalse);
      expect(c.whenEpochMs, isNull);
    });

    test('timed set: counts down to its end under the exercise name', () {
      final c = contentFor(
        SetCountdown(endsAt: end, label: 'Plank · set 2 of 3'),
      );
      expect(c.title, 'Timed set');
      expect(c.line, 'Plank · set 2 of 3');
      expect(c.usesChronometer, isTrue);
      expect(c.countDown, isTrue);
      expect(c.whenEpochMs, end.millisecondsSinceEpoch);
    });

    test('paused timed set: static text, no chronometer', () {
      final c = contentFor(
        const SetPaused(
          remaining: Duration(seconds: 12),
          label: 'Plank · set 2 of 3',
        ),
      );
      expect(c.pausedTimer, '0:12 paused');
      expect(c.line, 'Plank · set 2 of 3');
      expect(c.usesChronometer, isFalse);
    });

    test('ready for set: static GO text, no chronometer', () {
      final c = contentFor(
        const ReadyForSet(label: 'Bench Press', setText: 'Set 3 of 4'),
      );
      expect(c.title, 'Workout in progress');
      expect(c.body, 'Bench Press');
      expect(c.line, 'Bench Press');
      expect(c.pausedTimer, 'GO · Set 3 of 4');
      expect(c.usesChronometer, isFalse);
      expect(c.countDown, isFalse);
      expect(c.whenEpochMs, isNull);
    });

    test('ready for set without a planned count: just GO', () {
      final c = contentFor(const ReadyForSet(label: 'Bench Press'));
      expect(c.pausedTimer, 'GO');
      expect(c.line, 'Bench Press');
    });

    test('equal notices give equal content', () {
      expect(
        contentFor(RestCountdown(endsAt: end, nextLabel: 'A')),
        contentFor(RestCountdown(endsAt: end, nextLabel: 'A')),
      );
    });
  });

  group('native payload', () {
    final end = DateTime.utc(2026, 11, 26, 10, 1, 30);

    test('rest countdown', () {
      final p = nativePayloadFor(
        contentFor(RestCountdown(endsAt: end, nextLabel: 'Bench Press')),
      );
      expect(p['mode'], 'countdown');
      expect(p['targetEpochMs'], end.millisecondsSinceEpoch);
      expect(p['title'], 'Rest');
      expect(p['line'], 'Rest · Next: Bench Press');
    });

    test('ready for set is static with the GO big text', () {
      final p = nativePayloadFor(
        contentFor(
          const ReadyForSet(label: 'Bench Press', setText: 'Set 3 of 4'),
        ),
      );
      expect(p['mode'], 'static');
      expect(p['bigText'], 'GO · Set 3 of 4');
      expect(p['line'], 'Bench Press');
      expect(p['targetEpochMs'], isNull);
    });

    test('empty label falls back to just Rest', () {
      expect(
        contentFor(RestCountdown(endsAt: end, nextLabel: '')).line,
        'Rest',
      );
    });

    test('paused rest is static', () {
      final p = nativePayloadFor(
        contentFor(
          const RestPaused(remaining: Duration(seconds: 45), nextLabel: 'A'),
        ),
      );
      expect(p['mode'], 'static');
      expect(p['line'], 'Rest · Next: A');
      expect(p['bigText'], '0:45 paused');
      expect(p['targetEpochMs'], isNull);
    });
  });

  group('plugin port update', () {
    const channel = MethodChannel('record_to_fit/workout_notification');
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
    });

    test('update goes through the native channel', () async {
      final end = DateTime.utc(2026, 11, 26, 10);
      final content = contentFor(RestCountdown(endsAt: end, nextLabel: 'A'));
      await PluginWorkoutNotificationPort().update(content);
      expect(calls.single.method, 'update');
      expect(
        Map<String, Object?>.from(calls.single.arguments as Map),
        nativePayloadFor(content),
      );
    });

    test('the delayed re-send after start uses the native update', () async {
      final port = _StartStubPort();
      final s = LocalNotificationsWorkoutService(
        port: port,
        resendDelay: const Duration(milliseconds: 20),
        lateResendDelay: const Duration(milliseconds: 50),
      );
      await s.show(ReadyForSet(label: 'A'));
      expect(calls, isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(port.started, 1);
      expect(calls, hasLength(2));
      expect(calls.first.method, 'update');
      expect((calls.first.arguments as Map)['line'], 'A');
    });
  });

  group('service', () {
    test(
      'first notice starts the foreground service, later ones only update',
      () async {
        final port = _Port();
        final s = LocalNotificationsWorkoutService(port: port);
        final end = DateTime.utc(2026, 11, 26, 10);
        await s.show(ReadyForSet(label: 'A'));
        await s.show(RestCountdown(endsAt: end, nextLabel: 'B'));
        await s.show(ReadyForSet(label: 'C'));
        expect(port.events, ['start A', 'update Next: B', 'update C']);
      },
    );

    test('after stop the next notice starts the service again', () async {
      final port = _Port();
      final s = LocalNotificationsWorkoutService(port: port);
      await s.show(ReadyForSet(label: 'A'));
      await s.stop();
      await s.show(ReadyForSet(label: 'B'));
      expect(port.events, ['start A', 'stop', 'start B']);
    });

    test(
      'a start followed by a quick update re-sends the newest content',
      () async {
        final port = _Port();
        final s = LocalNotificationsWorkoutService(
          port: port,
          resendDelay: const Duration(milliseconds: 20),
          lateResendDelay: const Duration(milliseconds: 50),
        );
        await s.show(ReadyForSet(label: 'A'));
        await s.show(ReadyForSet(label: 'B'));
        expect(port.events, ['start A', 'update B']);
        await Future<void>.delayed(const Duration(milliseconds: 35));
        expect(port.events, ['start A', 'update B', 'update B']);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(port.events, ['start A', 'update B', 'update B', 'update B']);
      },
    );

    test('stopping before the delay re-sends nothing', () async {
      final port = _Port();
      final s = LocalNotificationsWorkoutService(
        port: port,
        resendDelay: const Duration(milliseconds: 20),
        lateResendDelay: const Duration(milliseconds: 50),
      );
      await s.show(ReadyForSet(label: 'A'));
      await s.stop();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(port.events, ['start A', 'stop']);
    });

    test('a failed start is retried as a start', () async {
      final port = _FailingStartPort();
      final s = LocalNotificationsWorkoutService(port: port);
      await expectLater(s.show(ReadyForSet(label: 'A')), throwsStateError);
      await s.show(ReadyForSet(label: 'A'));
      expect(port.events, ['start A']);
    });
  });

  group('notice sync', () {
    late AppDatabase db;
    late _Service service;
    late ProviderContainer c;
    late DateTime now;
    late int routineId;

    Future<void> addExercise(String id, String name) => db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: id,
            name: name,
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );

    setUp(() async {
      now = DateTime(2026, 11, 26, 10);
      db = AppDatabase.forTesting();
      service = _Service();
      await addExercise('a', 'Bench Press');
      final routines = RoutineRepo(db);
      routineId = await routines.create('Push Day');
      await routines.addExercise(routineId, 'a');
      final item = (await routines.get(routineId)).items.first.$1;
      await routines.updateItem(
        RoutineExercisesCompanion(
          id: Value(item.id),
          targetSets: const Value(4),
          restSeconds: const Value(60),
        ),
      );
      c = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          workoutClockProvider.overrideWithValue(() => now),
          restAlarmProvider.overrideWithValue(_Alarm()),
          workoutServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(c.dispose);
      addTearDown(db.close);
      c.read(workoutNoticeSyncProvider);
    });

    Future<void> settle() => pumpEventQueue();

    Future<void> logSet() async {
      final rest = await c
          .read(workoutSessionProvider.notifier)
          .completeSet(const SetValues(weightKg: 80, reps: 8));
      await c
          .read(restControllerProvider.notifier)
          .start(rest, exerciseName: 'Bench Press');
      await settle();
    }

    test('start shows GO for the set about to be done', () async {
      await c.read(workoutSessionProvider.notifier).startFromRoutine(routineId);
      await settle();
      final n = service.shown.single as ReadyForSet;
      expect(n.label, 'Bench Press');
      expect(n.setText, 'Set 1 of 4');
    });

    test(
      'set logged: rest countdown; +30 s; pause; resume; skip; finish',
      () async {
        await c
            .read(workoutSessionProvider.notifier)
            .startFromRoutine(routineId);
        await logSet();
        final end = now.add(const Duration(seconds: 60));
        var n = service.shown.last as RestCountdown;
        expect(n.endsAt, end);
        expect(n.nextLabel, 'Bench Press · set 2 of 4');

        final rest = c.read(restControllerProvider.notifier);
        await rest.addSeconds(30);
        await settle();
        n = service.shown.last as RestCountdown;
        expect(n.endsAt, end.add(const Duration(seconds: 30)));

        now = now.add(const Duration(seconds: 10));
        await rest.pause();
        await settle();
        final p = service.shown.last as RestPaused;
        expect(p.remaining, const Duration(seconds: 80));

        await rest.resume();
        await settle();
        expect(service.shown.last, isA<RestCountdown>());

        await rest.cancel();
        await settle();
        final ready = service.shown.last as ReadyForSet;
        expect(ready.label, 'Bench Press');
        expect(ready.setText, 'Set 2 of 4');

        await c.read(workoutSessionProvider.notifier).finish();
        await settle();
        expect(service.events.last, 'stop');
        // One stop on the first sync (no workout yet), one when it ends.
        expect(service.events.where((e) => e == 'stop'), hasLength(2));
      },
    );

    test('rest ending on its own switches the countdown to GO', () async {
      await c.read(workoutSessionProvider.notifier).startFromRoutine(routineId);
      await logSet();
      expect(service.shown.last, isA<RestCountdown>());
      now = now.add(const Duration(seconds: 61));
      await c.read(restControllerProvider.notifier).expireIfDue();
      await settle();
      final n = service.shown.last as ReadyForSet;
      expect(n.setText, 'Set 2 of 4');
    });

    test('repeated identical state does not re-show', () async {
      await c.read(workoutSessionProvider.notifier).startFromRoutine(routineId);
      await settle();
      final before = service.shown.length;
      c.read(workoutSessionProvider.notifier).goToExercise(0);
      await c.read(restControllerProvider.notifier).cancel();
      await settle();
      expect(service.shown, hasLength(before));
    });

    test('ad-hoc exercise shows the name only', () async {
      await c.read(workoutSessionProvider.notifier).startEmpty();
      await c.read(workoutSessionProvider.notifier).addExercise('a');
      await settle();
      final n = service.shown.last as ReadyForSet;
      expect(n.label, 'Bench Press');
      expect(n.setText, isNull);
    });
    test('a failed show is retried with the same notice', () async {
      service.failShows = 1;
      await c.read(workoutSessionProvider.notifier).startFromRoutine(routineId);
      await settle();
      expect(service.shown, isEmpty);
      // Any later change that yields the same content sends it again.
      await c.read(restControllerProvider.notifier).cancel();
      await settle();
      expect(service.shown.single, isA<ReadyForSet>());
    });

    test('with no workout, the first sync sends one stop', () async {
      await settle();
      expect(service.events, ['stop']);
      await c.read(restControllerProvider.notifier).cancel();
      await settle();
      expect(service.events, ['stop']);
    });
  });
}

class _FailingStartPort extends _Port {
  var _first = true;
  @override
  Future<void> startForeground(NotificationContent c) async {
    if (_first) {
      _first = false;
      throw StateError('refused');
    }
    await super.startForeground(c);
  }
}

/// Real native update, stubbed plugin start (no plugin in tests).
class _StartStubPort extends PluginWorkoutNotificationPort {
  var started = 0;
  @override
  Future<void> startForeground(NotificationContent c) async => started++;
}
