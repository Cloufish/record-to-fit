import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/app_shell.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/controller_actions.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/rest_end_alert.dart';
import 'package:record_to_fit/platform/screen_awake.dart';
import 'package:record_to_fit/platform/workout_lock.dart';
import 'package:record_to_fit/platform/workout_service.dart';

import 'fake_lock.dart';

class _RestAlarm implements RestAlarmScheduler {
  final ends = <DateTime>[];
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async =>
      ends.add(at);
  @override
  Future<void> cancel() async {}
  @override
  Future<void> clearShown() async {}
}

class _SetAlarm implements SetAlarmScheduler {
  final calls = <String>[];
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async =>
      calls.add('$exerciseName ${at.minute}:${at.second}');
  @override
  Future<void> cancel() async => calls.add('cancel');
}

class _Alert implements RestEndAlert {
  int fired = 0;
  @override
  Future<void> fire() async => fired++;
}

class _Service implements WorkoutService {
  final shown = <WorkoutNotice>[];
  @override
  Future<void> show(WorkoutNotice notice) async => shown.add(notice);
  @override
  Future<void> stop() async {}
}

class _Granted implements PermissionChecker {
  @override
  Future<Map<PermissionItem, bool>> checkAll() async => {
    for (final p in PermissionItem.values) p: true,
  };
  @override
  Future<void> request(PermissionItem item) async {}
  @override
  Future<void> acknowledgeColorOs() async {}
}

class _Awake implements ScreenAwake {
  @override
  Future<void> enable() async {}
  @override
  Future<void> disable() async {}
}

void main() {
  late AppDatabase db;
  late _RestAlarm restAlarm;
  late _SetAlarm setAlarm;
  late _Alert alert;
  late _Service service;
  late int routineId;
  late DateTime now;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump(const Duration(milliseconds: 10));
    }
  }

  /// Lets [seconds] pass one tick at a time.
  Future<void> run(WidgetTester t, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      now = now.add(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
    }
    await settle(t);
  }

  /// Lets [d] pass without a single tick, as while the phone sleeps.
  Future<void> jump(WidgetTester t, Duration d) async {
    now = now.add(d);
    await t.pump(const Duration(seconds: 1));
    await settle(t);
  }

  Future<void> addLine(
    String id,
    String name, {
    SetType type = SetType.timed,
    int sets = 2,
    int? seconds = 30,
    int rest = 60,
  }) async {
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: id,
            name: name,
            category: 'strength',
            primaryMuscles: const ['abdominals'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: type,
            isCustom: false,
          ),
        );
    final routines = RoutineRepo(db);
    final item = await routines.addExercise(routineId, id);
    await routines.updateItem(
      RoutineExercisesCompanion(
        id: Value(item),
        targetSets: Value(sets),
        targetSeconds: Value(seconds),
        restSeconds: Value(rest),
      ),
    );
  }

  setUp(() async {
    now = DateTime(2026, 3, 1, 10);
    restAlarm = _RestAlarm();
    setAlarm = _SetAlarm();
    alert = _Alert();
    service = _Service();
    db = AppDatabase.forTesting();
    routineId = await RoutineRepo(db).create('Core');
  });

  Future<void> start(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          routinePhaseTagsProvider.overrideWith((ref) async => const {}),
          workoutClockProvider.overrideWithValue(() => now),
          restAlarmProvider.overrideWithValue(restAlarm),
          setAlarmProvider.overrideWithValue(setAlarm),
          restEndAlertProvider.overrideWithValue(alert),
          workoutServiceProvider.overrideWithValue(service),
          permissionCheckerProvider.overrideWithValue(_Granted()),
          screenAwakeProvider.overrideWithValue(_Awake()),
          lockTaskPlatformProvider.overrideWithValue(FakeLockTask()),
        ],
        child: const MaterialApp(home: AppShell()),
      ),
    );
    await settle(t);
    await t.tap(find.text('Start'));
    await settle(t);
  }

  Future<void> teardown(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  void leaveApp(WidgetTester t) => [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ].forEach(t.binding.handleAppLifecycleStateChanged);

  void returnToApp(WidgetTester t) => [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ].forEach(t.binding.handleAppLifecycleStateChanged);

  Finder k(String key) => find.byKey(Key(key));
  String text(WidgetTester t, String key) => t.widget<Text>(k(key)).data!;

  Future<void> tap(WidgetTester t, String key) async {
    await t.tap(k(key));
    await settle(t);
  }

  Future<List<int?>> logged(WidgetTester t) async => [
    for (final s in (await t.runAsync(() => db.select(db.workoutSets).get()))!)
      s.seconds,
  ];

  testWidgets('a whole timed exercise runs without a tap', (t) async {
    await addLine('plank', 'Plank');
    await start(t);
    await run(t, 1);
    expect(k('ready-panel'), findsOneWidget);
    expect(text(t, 'ready-countdown'), '10');
    await run(t, 9);
    expect(text(t, 'ready-countdown'), '1');
    expect(alert.fired, 0);

    await run(t, 1);
    expect(k('ready-panel'), findsNothing);
    expect(text(t, 'set-timer-countdown'), '0:30');
    expect(alert.fired, 1, reason: 'a buzz says go');
    expect(setAlarm.calls, ['Plank 0:41']);
    expect(k('set-done'), findsNothing, reason: 'the entry is locked');
    expect(
      service.shown.last,
      isA<SetCountdown>()
          .having((n) => n.label, 'label', 'Plank · set 1 of 2')
          .having(
            (n) => n.endsAt,
            'endsAt',
            now.add(const Duration(seconds: 30)),
          ),
    );

    await run(t, 29);
    expect(text(t, 'set-timer-countdown'), '0:01');
    expect(await logged(t), isEmpty);
    await run(t, 1);
    expect(await logged(t), [30]);
    expect(alert.fired, 2);
    expect(setAlarm.calls.last, 'cancel', reason: 'the app itself alerted');
    expect(k('rest-panel'), findsOneWidget);
    expect(restAlarm.ends.single, now.add(const Duration(seconds: 60)));

    // Straight after a rest there is less time to get ready.
    await run(t, 60);
    expect(k('rest-panel'), findsNothing);
    expect(text(t, 'ready-countdown'), '5');
    await run(t, 5 + 30);
    expect(await logged(t), [30, 30]);

    // All sets done: nothing starts again.
    await run(t, 30);
    expect(k('ready-panel'), findsNothing);
    expect(k('set-timer-panel'), findsNothing);
    expect(await logged(t), [30, 30]);
    await teardown(t);
  });

  testWidgets('it carries on into the next timed exercise and stops at one '
      'done in reps', (t) async {
    await addLine('plank', 'Plank', sets: 1, rest: 0);
    await addLine('hang', 'Dead Hang', sets: 1, seconds: 20, rest: 0);
    await addLine('row', 'Row', type: SetType.weightReps);
    await start(t);
    await run(t, 1 + 10 + 30);
    expect(await logged(t), [30]);
    expect(text(t, 'exercise-name'), 'Dead Hang');
    await run(t, 1);
    expect(text(t, 'ready-countdown'), '10');
    await run(t, 10 + 20);
    expect(await logged(t), [30, 20]);
    expect(text(t, 'exercise-name'), 'Row');
    await run(t, 60);
    expect(k('ready-panel'), findsNothing);
    expect(await logged(t), [30, 20]);
    await teardown(t);
  });

  testWidgets('Done stops early and logs the time that was done', (t) async {
    await addLine('plank', 'Plank');
    await start(t);
    await run(t, 1);
    await tap(t, 'ready-start');
    expect(text(t, 'set-timer-countdown'), '0:30');
    await run(t, 18);
    await tap(t, 'set-timer-done');
    expect(await logged(t), [18]);
    expect(k('rest-panel'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('pausing stops the clock, before and during the set', (t) async {
    await addLine('plank', 'Plank');
    await start(t);
    await run(t, 3);
    await tap(t, 'ready-pause');
    final left = text(t, 'ready-countdown');
    await run(t, 60);
    expect(text(t, 'ready-countdown'), left);
    expect(k('set-done'), findsOneWidget, reason: 'can be logged by hand');

    await tap(t, 'ready-pause');
    await run(t, 10);
    expect(k('set-timer-panel'), findsOneWidget);
    await tap(t, 'set-timer-pause');
    final setLeft = text(t, 'set-timer-countdown');
    expect(service.shown.last, isA<SetPaused>());
    expect(setAlarm.calls.last, 'cancel');
    await run(t, 60);
    expect(text(t, 'set-timer-countdown'), setLeft);
    expect(await logged(t), isEmpty);
    await tap(t, 'set-timer-pause');
    await run(t, 30);
    expect(await logged(t), [30]);
    await teardown(t);
  });

  testWidgets('Restart gives time to get ready again and logs nothing', (
    t,
  ) async {
    await addLine('plank', 'Plank');
    await start(t);
    await run(t, 1 + 10 + 12);
    await tap(t, 'set-timer-restart');
    expect(text(t, 'ready-countdown'), '10');
    expect(await logged(t), isEmpty);
    await run(t, 10);
    expect(text(t, 'set-timer-countdown'), '0:30');
    await teardown(t);
  });

  testWidgets('changing the time restarts "Get ready" and is what runs', (
    t,
  ) async {
    await addLine('plank', 'Plank');
    await start(t);
    await run(t, 8);
    expect(text(t, 'ready-countdown'), '3');
    await tap(t, 'seconds-plus');
    await run(t, 1);
    expect(text(t, 'ready-countdown'), '10');
    await run(t, 10);
    expect(text(t, 'set-timer-countdown'), '1:00');
    await teardown(t);
  });

  testWidgets('it waits while the keyboard or a dialog is open', (t) async {
    await addLine('plank', 'Plank');
    await start(t);
    await run(t, 5);
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    await run(t, 30);
    expect(k('set-timer-panel'), findsNothing);
    t.view.resetViewInsets();
    await t.pump();
    await run(t, 5);
    expect(text(t, 'ready-countdown'), '5');

    await tap(t, 'workout-menu');
    await run(t, 30);
    expect(k('set-timer-panel'), findsNothing);
    await t.tapAt(const Offset(5, 900));
    await settle(t);
    await run(t, 11);
    expect(k('set-timer-panel'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('going to another exercise drops the running timer', (t) async {
    await addLine('plank', 'Plank');
    await addLine('row', 'Row', type: SetType.weightReps);
    await start(t);
    await run(t, 1 + 10 + 5);
    expect(k('set-timer-panel'), findsOneWidget);
    await tap(t, 'workout-menu');
    await t.tap(find.text('Skip exercise'));
    await settle(t);
    await run(t, 60);
    expect(k('set-timer-panel'), findsNothing);
    expect(setAlarm.calls.last, 'cancel');
    expect(await logged(t), isEmpty);
    await teardown(t);
  });

  testWidgets('nothing starts without a time, then the first time starts it', (
    t,
  ) async {
    await addLine('plank', 'Plank', seconds: null);
    await start(t);
    await run(t, 30);
    expect(k('ready-panel'), findsNothing);
    await tap(t, 'seconds-plus');
    await run(t, 1);
    expect(text(t, 'ready-countdown'), '10');
    await teardown(t);
  });

  testWidgets('a set that ends while the phone sleeps is logged in full and '
      'the rest counts from its end', (t) async {
    await addLine('plank', 'Plank');
    await start(t);
    await run(t, 1 + 10);
    final end = now.add(const Duration(seconds: 30));
    await jump(t, const Duration(seconds: 50));
    expect(await logged(t), [30]);
    expect(restAlarm.ends.single, end.add(const Duration(seconds: 60)));
    await teardown(t);
  });

  testWidgets('with the app in the background the alarm is left to ring', (
    t,
  ) async {
    await addLine('plank', 'Plank');
    await start(t);
    await run(t, 1 + 10);
    leaveApp(t);
    await run(t, 30);
    expect(await logged(t), [30]);
    expect(setAlarm.calls, ['Plank 0:41'], reason: 'not cancelled');
    expect(alert.fired, 1, reason: 'only the start');
    returnToApp(t);
    await teardown(t);
  });

  testWidgets('no set starts while another app is open', (t) async {
    await addLine('plank', 'Plank');
    await start(t);
    await run(t, 1);
    await tap(t, 'set-done');
    expect(await logged(t), [30]);
    leaveApp(t);
    await run(t, 60 + 120);
    expect(await logged(t), [30], reason: 'nobody did the second set');
    expect(setAlarm.calls, isEmpty);

    returnToApp(t);
    await run(t, 1);
    expect(text(t, 'ready-countdown'), '9');
    await run(t, 9 + 30);
    expect(await logged(t), [30, 30]);
    await teardown(t);
  });

  testWidgets('the timer keeps going while the workout screen is closed', (
    t,
  ) async {
    await addLine('plank', 'Plank');
    await start(t);
    await run(t, 1 + 10 + 5);
    await t.pageBack();
    await t.pumpAndSettle();
    await run(t, 10);
    await t.tap(find.text('Resume workout'));
    await settle(t);
    await run(t, 1);
    expect(k('set-timer-panel'), findsOneWidget);
    await run(t, 15);
    expect(await logged(t), [30]);
    await teardown(t);
  });

  testWidgets('a gamepad can pause the timer and end it with Complete set', (
    t,
  ) async {
    await SettingsRepo(db).setControllerMapping(
      ControllerMapping.defaults.assign(
        ControllerAction.togglePauseRest,
        LogicalKeyboardKey.gameButtonX.keyId,
      ),
    );
    await addLine('plank', 'Plank');
    await start(t);
    await run(t, 1 + 10 + 12);
    await t.sendKeyEvent(LogicalKeyboardKey.gameButtonX);
    await settle(t);
    expect(find.text('Timer paused'), findsWidgets);
    await run(t, 20);
    expect(await logged(t), isEmpty);
    await t.sendKeyEvent(LogicalKeyboardKey.gameButtonA);
    await settle(t);
    expect(await logged(t), [12]);
    expect(find.text('Set 1 logged'), findsOneWidget);
    await teardown(t);
  });
}
