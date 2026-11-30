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
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/screen_awake.dart';
import 'package:record_to_fit/platform/workout_service.dart';
import 'package:record_to_fit/platform/workout_lock.dart';

import 'fake_lock.dart';

import 'package:record_to_fit/ui/workout/active_workout_screen.dart';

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
  late _Alarm alarm;
  late _Service service;
  late int routineId;
  var now = DateTime(2026, 3, 1, 10);
  final keyA = LogicalKeyboardKey.gameButtonA;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  /// Moves the fake clock and lets the 1 s ticker notice.
  Future<void> advance(WidgetTester t, Duration d) async {
    now = now.add(d);
    await t.pump(const Duration(seconds: 1));
    await settle(t);
  }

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
    now = DateTime(2026, 3, 1, 10);
    alarm = _Alarm();
    service = _Service();
    db = AppDatabase.forTesting();
    await addExercise('a', 'Bench Press');
    await addExercise('b', 'Squat');
    final routines = RoutineRepo(db);
    routineId = await routines.create('Push Day');
    await routines.addExercise(routineId, 'a');
  });

  Future<void> pumpShell(WidgetTester t, {bool start = true}) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          routinePhaseTagsProvider.overrideWith((ref) async => const {}),
          workoutClockProvider.overrideWithValue(() => now),
          restAlarmProvider.overrideWithValue(alarm),
          workoutServiceProvider.overrideWithValue(service),
          permissionCheckerProvider.overrideWithValue(_Granted()),
          screenAwakeProvider.overrideWithValue(_Awake()),
          lockTaskPlatformProvider.overrideWithValue(FakeLockTask()),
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

  Future<void> teardown(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  Future<void> tapDone(WidgetTester t) async {
    await t.tap(find.byKey(const Key('set-done')));
    await settle(t);
  }

  bool fieldsEnabled(WidgetTester t) =>
      t.widget<TextField>(find.byKey(const Key('weight-field'))).enabled ??
      true;

  Future<void> setRoutine({int? sets, int? rest}) async {
    final item = (await RoutineRepo(db).get(routineId)).items.first.$1;
    await RoutineRepo(db).updateItem(
      RoutineExercisesCompanion(
        id: Value(item.id),
        targetSets: sets == null ? const Value.absent() : Value(sets),
        restSeconds: rest == null ? const Value.absent() : Value(rest),
      ),
    );
  }

  testWidgets('Done locks the fields and hides Done; rest end unlocks with the '
      'prefilled values', (t) async {
    await pumpShell(t);
    await t.enterText(find.byKey(const Key('weight-field')), '80');
    await t.enterText(find.byKey(const Key('reps-field')), '8');
    await tapDone(t);

    expect(find.byKey(const Key('rest-panel')), findsOneWidget);
    expect(fieldsEnabled(t), isFalse);
    expect(find.byKey(const Key('set-done')), findsNothing);

    await advance(t, const Duration(seconds: 91));
    expect(find.byKey(const Key('rest-panel')), findsNothing);
    expect(fieldsEnabled(t), isTrue);
    expect(find.byKey(const Key('set-done')), findsOneWidget);
    // Reseeded for set 2 by the usual prefill rules (the routine target).
    final reps = t.widget<TextField>(find.byKey(const Key('reps-field')));
    expect(reps.controller!.text, '10');
    await teardown(t);
  });

  testWidgets('Skip unlocks', (t) async {
    await pumpShell(t);
    await tapDone(t);
    expect(fieldsEnabled(t), isFalse);
    await t.tap(find.byKey(const Key('rest-skip')));
    await settle(t);
    expect(fieldsEnabled(t), isTrue);
    expect(find.byKey(const Key('set-done')), findsOneWidget);
    await teardown(t);
  });

  testWidgets('a rest of 0 s does not lock', (t) async {
    await setRoutine(rest: 0);
    await pumpShell(t);
    await tapDone(t);
    expect(find.byKey(const Key('rest-panel')), findsNothing);
    expect(fieldsEnabled(t), isTrue);
    expect(alarm.calls, isEmpty);
    await teardown(t);
  });

  testWidgets('a warm-up set locks too', (t) async {
    await pumpShell(t);
    await t.tap(find.byKey(const Key('warmup-toggle')));
    await t.pump();
    await tapDone(t);
    expect(find.byKey(const Key('rest-panel')), findsOneWidget);
    expect(fieldsEnabled(t), isFalse);
    await teardown(t);
  });

  testWidgets('after the last planned set there is no rest, Finish shows', (
    t,
  ) async {
    await setRoutine(sets: 1);
    await pumpShell(t);
    await tapDone(t);
    expect(find.byKey(const Key('rest-panel')), findsNothing);
    expect(alarm.calls, isEmpty);
    expect(find.text('All sets done — finish workout'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('controller A during rest logs nothing and says Resting', (
    t,
  ) async {
    await pumpShell(t);
    await tapDone(t);
    await advance(t, const Duration(seconds: 6));
    await t.sendKeyDownEvent(keyA);
    await t.sendKeyUpEvent(keyA);
    await settle(t);
    expect(find.textContaining('Resting — 1:24 left'), findsOneWidget);
    final rows = await t.runAsync(() => db.select(db.workoutSets).get());
    expect(rows, hasLength(1));
    await teardown(t);
  });

  testWidgets('skipping an exercise during rest still works', (t) async {
    await RoutineRepo(db).addExercise(routineId, 'b');
    await pumpShell(t);
    await tapDone(t);
    await t.tap(find.byKey(const Key('workout-menu')));
    await t.pumpAndSettle();
    await t.tap(find.text('Skip exercise'));
    await settle(t);
    expect(find.text('Squat — set 1 of 3'), findsOneWidget);
    expect(fieldsEnabled(t), isFalse);
    await teardown(t);
  });

  testWidgets('Go to exercise during rest keeps the lock', (t) async {
    await RoutineRepo(db).addExercise(routineId, 'b');
    await pumpShell(t);
    await tapDone(t);
    await t.tap(find.byKey(const Key('workout-menu')));
    await t.pumpAndSettle();
    await t.tap(find.text('Go to exercise'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ListTile, 'Squat'));
    await settle(t);
    expect(find.text('Squat — set 1 of 3'), findsOneWidget);
    expect(find.byKey(const Key('rest-panel')), findsOneWidget);
    expect(fieldsEnabled(t), isFalse);
    await teardown(t);
  });

  Future<String?> savedRest(WidgetTester t) async =>
      await t.runAsync<String?>(() => SettingsRepo(db).restCurrent());

  testWidgets('Finish clears the saved rest', (t) async {
    await pumpShell(t);
    await tapDone(t);
    expect(await savedRest(t), isNotNull);
    await t.tap(find.byKey(const Key('finish-workout')));
    await settle(t);
    expect(await savedRest(t), isNull);
    await teardown(t);
  });

  testWidgets('Discard clears the saved rest', (t) async {
    await pumpShell(t);
    await tapDone(t);
    expect(await savedRest(t), isNotNull);
    await t.tap(find.byKey(const Key('workout-menu')));
    await t.pumpAndSettle();
    await t.tap(find.text('Discard workout'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Discard'));
    await settle(t);
    expect(await savedRest(t), isNull);
    await teardown(t);
  });

  Future<void> restart(WidgetTester t) async {
    // Same database, brand-new container: what a process kill leaves behind.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await pumpShell(t, start: false);
    await t.tap(find.text('Resume'));
    await settle(t);
  }

  testWidgets('app restart mid-rest restores the remaining rest and lock', (
    t,
  ) async {
    await pumpShell(t);
    await tapDone(t);
    now = now.add(const Duration(seconds: 30));
    alarm.calls.clear();
    service.shown.clear();
    await restart(t);

    expect(find.byKey(const Key('rest-panel')), findsOneWidget);
    expect(find.text('1:00'), findsOneWidget);
    // The very first notice already shows the restored rest.
    expect(service.shown.first, isA<RestCountdown>());
    expect(fieldsEnabled(t), isFalse);
    expect(alarm.calls, ['schedule']);
    await teardown(t);
  });

  testWidgets('app restart after the rest ended is unlocked', (t) async {
    await pumpShell(t);
    await tapDone(t);
    now = now.add(const Duration(minutes: 5));
    alarm.calls.clear();
    await restart(t);

    expect(find.byKey(const Key('rest-panel')), findsNothing);
    expect(fieldsEnabled(t), isTrue);
    expect(alarm.calls, isNot(contains('schedule')));
    final saved = await t.runAsync(
      () =>
          ProviderScope.containerOf(t.element(find.byType(AppShell)))
              .read(settingsRepoProvider)
              .restCurrent(),
    );
    expect(saved, isNull);
    await teardown(t);
  });

  testWidgets('workout clock counts up from the stored start', (t) async {
    await pumpShell(t);
    expect(find.text('⏱ 00:00'), findsOneWidget);
    await advance(t, const Duration(seconds: 83));
    expect(find.text('⏱ 01:23'), findsOneWidget);
    await advance(t, const Duration(hours: 1));
    expect(find.text('⏱ 1:01:23'), findsOneWidget);
    await teardown(t);
  });

  test('formatElapsed', () {
    expect(formatElapsed(const Duration(seconds: 5)), '00:05');
    expect(formatElapsed(const Duration(minutes: 23, seconds: 41)), '23:41');
    expect(
      formatElapsed(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
  });
}
