import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/app_shell.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/controller_actions.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/screen_awake.dart';
import 'package:record_to_fit/platform/workout_service.dart';

import 'workout_header_helper.dart';

class _Alarm implements RestAlarmScheduler {
  final calls = <String>[];
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async =>
      calls.add('schedule');
  @override
  Future<void> cancel() async => calls.add('cancel');
  @override
  Future<void> clearShown() async {}
}

class _Service implements WorkoutService {
  @override
  Future<void> show(WorkoutNotice notice) async {}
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
  final calls = <String>[];
  @override
  Future<void> enable() async => calls.add('enable');
  @override
  Future<void> disable() async => calls.add('disable');
}

void main() {
  late AppDatabase db;
  late _Alarm alarm;
  late _Awake awake;
  var now = DateTime(2026, 3, 1, 10);
  final keyA = LogicalKeyboardKey.gameButtonA;
  final keyU = LogicalKeyboardKey.keyU;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> press(WidgetTester t, LogicalKeyboardKey k) async {
    await t.sendKeyDownEvent(k);
    await t.sendKeyUpEvent(k);
    await settle(t);
    // Let a replaced snackbar finish its hide/show transition.
    await t.pump(const Duration(seconds: 1));
  }

  Future<List<WorkoutSet>> rows(WidgetTester t) async =>
      (await t.runAsync(() => db.select(db.workoutSets).get()))!;

  setUp(() async {
    now = DateTime(2026, 3, 1, 10);
    alarm = _Alarm();
    awake = _Awake();
    db = AppDatabase.forTesting();
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'a',
            name: 'Bench Press',
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    final routines = RoutineRepo(db);
    final id = await routines.create('Push Day');
    await routines.addExercise(id, 'a');
  });

  Future<void> pumpShell(WidgetTester t, {bool start = true}) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          workoutClockProvider.overrideWithValue(() => now),
          restAlarmProvider.overrideWithValue(alarm),
          workoutServiceProvider.overrideWithValue(_Service()),
          permissionCheckerProvider.overrideWithValue(_Granted()),
          screenAwakeProvider.overrideWithValue(awake),
        ],
        child: const MaterialApp(home: AppShell()),
      ),
    );
    await settle(t);
    if (start) {
      await t.tap(find.text('Start'));
      await settle(t);
    }
  }

  Future<void> mapUndo(WidgetTester t) async {
    final repo = ProviderScope.containerOf(t.element(find.byType(AppShell)))
        .read(settingsRepoProvider);
    await t.runAsync(
      () => repo.setControllerMapping(
        ControllerMapping.defaults.assign(
          ControllerAction.undoLastSet,
          keyU.keyId,
        ),
      ),
    );
    await settle(t);
  }

  Future<void> teardown(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  testWidgets('controller A logs one set and starts rest', (t) async {
    await pumpShell(t);
    await press(t, keyA);

    final r = await rows(t);
    expect(r, hasLength(1));
    expect(find.byKey(const Key('rest-panel')), findsOneWidget);
    expect(alarm.calls, ['schedule']);
    expect(find.textContaining('logged'), findsOneWidget);
    expectWorkoutHeader('Bench Press', 'Set 2 of 3');
    await teardown(t);
  });

  testWidgets('controller logs the values currently in the fields', (t) async {
    await pumpShell(t);
    await t.enterText(find.byKey(const Key('weight-field')), '100');
    await t.enterText(find.byKey(const Key('reps-field')), '5');
    await press(t, keyA);

    final r = await rows(t);
    expect(r, hasLength(1));
    expect(r.single.weightKg, 100);
    expect(r.single.reps, 5);
    await teardown(t);
  });

  testWidgets('invalid fields log nothing and show an error', (t) async {
    await pumpShell(t);
    await t.enterText(find.byKey(const Key('weight-field')), '1.2.3');
    await t.pump();
    await press(t, keyA);

    expect(await rows(t), isEmpty);
    expect(find.textContaining('nothing logged'), findsOneWidget);
    expect(find.byKey(const Key('rest-panel')), findsNothing);
    await teardown(t);
  });

  testWidgets('double press within 600 ms logs once', (t) async {
    await pumpShell(t);
    await press(t, keyA);
    now = now.add(const Duration(milliseconds: 300));
    await press(t, keyA);

    expect(await rows(t), hasLength(1));
    await teardown(t);
  });

  testWidgets('B adds 30 s to a running rest', (t) async {
    await pumpShell(t);
    await press(t, keyA);
    expect(alarm.calls, ['schedule']);
    now = now.add(const Duration(seconds: 1));
    await press(t, LogicalKeyboardKey.gameButtonB);
    expect(alarm.calls, ['schedule', 'schedule']);
    await teardown(t);
  });

  testWidgets('undo needs a second press within 3 s', (t) async {
    await pumpShell(t);
    await mapUndo(t);
    await press(t, keyA);
    expect(await rows(t), hasLength(1));

    now = now.add(const Duration(seconds: 1));
    await press(t, keyU);
    expect(await rows(t), hasLength(1));
    expect(find.text('Press again to undo set 1'), findsOneWidget);

    now = now.add(const Duration(seconds: 1));
    await press(t, keyU);
    expect(await rows(t), isEmpty);
    expect(find.byKey(const Key('rest-panel')), findsNothing);
    expect(alarm.calls.last, 'cancel');
    expectWorkoutHeader('Bench Press', 'Set 1 of 3');
    await teardown(t);
  });

  testWidgets('undo prompt does not carry over to a newer set', (t) async {
    await pumpShell(t);
    await mapUndo(t);
    await press(t, keyA);
    now = now.add(const Duration(seconds: 1));
    await press(t, keyU);
    expect(find.text('Press again to undo set 1'), findsOneWidget);

    now = now.add(const Duration(seconds: 1));
    // Logging is locked during rest; skip it so a newer set can be logged.
    await t.tap(find.byKey(const Key('rest-skip')));
    await settle(t);
    await press(t, keyA);
    expect(await rows(t), hasLength(2));

    now = now.add(const Duration(seconds: 1));
    await press(t, keyU);
    expect(await rows(t), hasLength(2));
    expect(find.text('Press again to undo set 2'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('a second undo press after 3 s only re-prompts', (t) async {
    await pumpShell(t);
    await mapUndo(t);
    await press(t, keyA);
    await press(t, keyU);
    now = now.add(const Duration(seconds: 4));
    await press(t, keyU);
    expect(await rows(t), hasLength(1));
    await teardown(t);
  });

  testWidgets('keys ignored outside the workout screen', (t) async {
    await pumpShell(t, start: false);
    await t.tap(find.text('Library'));
    await settle(t);
    await press(t, keyA);
    expect(await rows(t), isEmpty);
    expect(find.textContaining('logged'), findsNothing);
    await teardown(t);
  });

  testWidgets('wakelock enabled on open and disabled on leave', (t) async {
    await pumpShell(t);
    expect(awake.calls, ['enable']);
    t.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle(t);
    await t.pump(const Duration(seconds: 1));
    expect(awake.calls, ['enable', 'disable']);
    await teardown(t);
  });
}
