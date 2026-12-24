import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/app_shell.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/workout_service.dart';
import 'package:record_to_fit/ui/workout/history_screen.dart';
import 'package:record_to_fit/ui/workout/start_workout.dart';
import 'package:record_to_fit/ui/workout/workout_tab.dart';

import 'hold_helper.dart';
import 'workout_header_helper.dart';

class FakeAlarm implements RestAlarmScheduler {
  final calls = <String>[];
  var cleared = 0;
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async =>
      calls.add('schedule $exerciseName');
  @override
  Future<void> cancel() async => calls.add('cancel');
  @override
  Future<void> clearShown() async => cleared++;
}

class FakeService implements WorkoutService {
  final calls = <String>[];
  @override
  Future<void> show(WorkoutNotice notice) async => calls.add('show');
  @override
  Future<void> stop() async => calls.add('stop');
}

class AllGranted implements PermissionChecker {
  @override
  Future<Map<PermissionItem, bool>> checkAll() async => {
    for (final p in PermissionItem.values) p: true,
  };
  @override
  Future<void> request(PermissionItem item) async {}
  @override
  Future<void> acknowledgeColorOs() async {}
}

void main() {
  late AppDatabase db;
  late FakeAlarm alarm;
  late FakeService service;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  setUp(() async {
    alarm = FakeAlarm();
    service = FakeService();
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

  Future<void> pumpTab(WidgetTester t) async {
    // The calendar sits above the routines; keep them inside the viewport.
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          restAlarmProvider.overrideWithValue(alarm),
          workoutServiceProvider.overrideWithValue(service),
          permissionCheckerProvider.overrideWithValue(AllGranted()),
        ],
        child: const MaterialApp(home: WorkoutTab()),
      ),
    );
    await settle(t);
  }

  Future<void> teardown(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  testWidgets('start routine, complete a set once despite a double tap, '
      'rest alarm follows the timer', (t) async {
    await pumpTab(t);
    expect(find.text('Push Day'), findsOneWidget);
    await t.tap(find.text('Start'));
    await settle(t);

    expectWorkoutHeader('Bench Press', 'Set 1 of 3');
    // The first sync stops any service left from a previous launch.
    expect(service.calls, ['stop', 'show']);

    // Two presses in the same frame (before any rebuild): one set only.
    final done = t.widget<FilledButton>(find.byKey(const Key('set-done')));
    done.onPressed!();
    done.onPressed!();
    await settle(t);
    final rows = await t.runAsync(() => db.select(db.workoutSets).get());
    expect(rows, hasLength(1));
    expect(alarm.calls, ['schedule Bench Press']);
    expect(alarm.cleared, 1, reason: 'previous Rest over cleared first');
    expectWorkoutHeader('Bench Press', 'Set 2 of 3');
    expect(find.byKey(const Key('rest-panel')), findsOneWidget);

    await t.tap(find.byKey(const Key('rest-plus30')));
    await settle(t);
    expect(alarm.calls.last, 'schedule Bench Press');
    expect(alarm.calls, hasLength(2));

    await t.tap(find.byKey(const Key('rest-pause')));
    await settle(t);
    expect(alarm.calls.last, 'cancel');

    await t.tap(find.byKey(const Key('rest-pause')));
    await settle(t);
    expect(alarm.calls.last, 'schedule Bench Press');

    await t.tap(find.byKey(const Key('rest-skip')));
    await settle(t);
    expect(alarm.calls.last, 'cancel');
    expect(find.byKey(const Key('rest-panel')), findsNothing);

    await holdFinish(t);
    await settle(t);
    expect(service.calls.last, 'stop');
    expect(alarm.calls.last, 'cancel');
    expect(find.text('Resume workout'), findsNothing);
    await teardown(t);
  });

  testWidgets('the last set of a workout starts no rest but clears the shown '
      'Rest over', (t) async {
    await pumpTab(t);
    await t.tap(find.text('Start'));
    await settle(t);
    Future<void> done() async {
      await t.tap(find.byKey(const Key('set-done')));
      await settle(t);
    }

    for (var i = 0; i < 2; i++) {
      await done();
      await t.tap(find.byKey(const Key('rest-skip')));
      await settle(t);
    }
    final before = alarm.cleared;
    int schedules() =>
        alarm.calls.where((c) => c.startsWith('schedule')).length;
    final scheduled = schedules();
    await done();
    expect(find.byKey(const Key('rest-panel')), findsNothing);
    expect(alarm.cleared, before + 1);
    expect(schedules(), scheduled);
    await teardown(t);
  });

  testWidgets('unfinished workout shows a resume card', (t) async {
    await t.runAsync(
      () => db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(startedAt: DateTime(2026, 3, 1, 10)),
          ),
    );
    await pumpTab(t);
    expect(find.byKey(const Key('resume-card')), findsOneWidget);
    await teardown(t);
  });

  testWidgets('app shell offers to resume an unfinished workout once', (
    t,
  ) async {
    await t.runAsync(
      () => db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              startedAt: DateTime(2026, 3, 1, 10),
              routineName: const Value('Push Day'),
            ),
          ),
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          restAlarmProvider.overrideWithValue(alarm),
          workoutServiceProvider.overrideWithValue(service),
          permissionCheckerProvider.overrideWithValue(AllGranted()),
        ],
        child: const MaterialApp(home: AppShell()),
      ),
    );
    await settle(t);
    expect(find.text('Resume workout from 2026-03-01 10:00?'), findsOneWidget);
    await t.tap(find.text('Discard'));
    await settle(t);
    expect(find.textContaining('Resume workout from'), findsNothing);
    // First sync stop, then the explicit stop for the leftover workout.
    expect(service.calls, ['stop', 'stop']);
    expect(await t.runAsync(() => db.select(db.workouts).get()), isEmpty);
    await teardown(t);
  });

  testWidgets('two concurrent startWorkout calls create one workout', (
    t,
  ) async {
    late WidgetRef captured;
    late BuildContext ctx;
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          restAlarmProvider.overrideWithValue(alarm),
          workoutServiceProvider.overrideWithValue(service),
          permissionCheckerProvider.overrideWithValue(AllGranted()),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              captured = ref;
              ctx = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    unawaited(startWorkout(ctx, captured));
    unawaited(startWorkout(ctx, captured));
    await settle(t);
    final rows = await t.runAsync(() => db.select(db.workouts).get());
    expect(rows, hasLength(1));
    await teardown(t);
  });

  testWidgets('history set count updates after deleting a set', (t) async {
    await t.runAsync(() async {
      final wid = await db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              startedAt: DateTime(2026, 3, 1, 10),
              finishedAt: Value(DateTime(2026, 3, 1, 11)),
            ),
          );
      for (var i = 0; i < 2; i++) {
        await db
            .into(db.workoutSets)
            .insert(
              WorkoutSetsCompanion.insert(
                workoutId: wid,
                exerciseId: 'a',
                exerciseOrder: 0,
                setIndex: i,
                setType: SetType.weightReps,
                completedAt: DateTime(2026, 3, 1, 10),
              ),
            );
      }
    });
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: HistoryScreen()),
      ),
    );
    await settle(t);
    expect(find.textContaining('2 sets'), findsOneWidget);
    await t.tap(find.textContaining('2 sets'));
    await settle(t);
    await settle(t);
    await settle(t);
    await t.tap(find.byTooltip('Delete set').first);
    await settle(t);
    await t.tap(find.text('Cancel'));
    await settle(t);
    expect(find.byTooltip('Delete set'), findsNWidgets(2));
    await t.tap(find.byTooltip('Delete set').first);
    await settle(t);
    await t.tap(find.byKey(const Key('confirm-delete-set')));
    await settle(t);
    await t.pageBack();
    await settle(t);
    await t.pumpAndSettle();
    expect(find.textContaining('1 set'), findsOneWidget);
    expect(find.textContaining('2 sets'), findsNothing);
    await teardown(t);
  });
}
