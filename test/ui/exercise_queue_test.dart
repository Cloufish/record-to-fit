import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/app_shell.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/routine_colors.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/screen_awake.dart';
import 'package:record_to_fit/platform/workout_service.dart';

class _Alarm implements RestAlarmScheduler {
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async {}
  @override
  Future<void> cancel() async {}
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
  @override
  Future<void> enable() async {}
  @override
  Future<void> disable() async {}
}

void main() {
  late AppDatabase db;
  late int routineId;
  final now = DateTime(2026, 3, 1, 10);

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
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
    db = AppDatabase.forTesting();
    await addExercise('a', 'Bench Press');
    await addExercise('b', 'Squat');
    await addExercise('c', 'Deadlift');
    final routines = RoutineRepo(db);
    routineId = await routines.create('Push Day');
    await routines.addExercise(routineId, 'a');
    await routines.addExercise(routineId, 'b');
  });

  Future<void> pumpShell(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          workoutClockProvider.overrideWithValue(() => now),
          restAlarmProvider.overrideWithValue(_Alarm()),
          workoutServiceProvider.overrideWithValue(_Service()),
          permissionCheckerProvider.overrideWithValue(_Granted()),
          screenAwakeProvider.overrideWithValue(_Awake()),
        ],
        child: const MaterialApp(home: AppShell()),
      ),
    );
    await settle(t);
    await t.tap(find.text('Start').first);
    await settle(t);
  }

  Future<void> teardown(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  /// Logs a set and, if a rest started, skips it.
  Future<void> logSet(WidgetTester t) async {
    await t.tap(find.byKey(const Key('set-done')));
    await settle(t);
    final skip = find.byKey(const Key('rest-skip'));
    if (skip.evaluate().isNotEmpty) {
      await t.tap(skip);
      await settle(t);
    }
  }

  Finder inKey(String key, String text) =>
      find.descendant(of: find.byKey(Key(key)), matching: find.text(text));

  testWidgets('strip shows Now with set progress and Next with its target', (
    t,
  ) async {
    await pumpShell(t);
    expect(inKey('queue-now', 'Bench Press'), findsOneWidget);
    expect(inKey('queue-now', 'set 1 of 3'), findsOneWidget);
    expect(inKey('queue-next', 'Squat'), findsOneWidget);
    expect(inKey('queue-next', '3 sets × 10'), findsOneWidget);
    await t.tap(find.byKey(const Key('set-done')));
    await settle(t);
    expect(inKey('queue-now', 'set 2 of 3'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('the last unfinished exercise shows Last exercise', (t) async {
    await pumpShell(t);
    await t.tap(find.byKey(const Key('queue-next')));
    await settle(t);
    // Bench Press is still unfinished, so it wraps around as Next.
    expect(inKey('queue-now', 'Squat'), findsOneWidget);
    expect(inKey('queue-next', 'Bench Press'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await logSet(t);
    }
    // Squat done: current moved to Bench Press, the only one left.
    expect(inKey('queue-now', 'Bench Press'), findsOneWidget);
    expect(find.text('Last exercise 🏁'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('all finished hides the strip', (t) async {
    await RoutineRepo(db)
        .removeItem((await RoutineRepo(db).get(routineId)).items.last.$1.id);
    await pumpShell(t);
    expect(find.text('Last exercise 🏁'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await logSet(t);
    }
    expect(find.byKey(const Key('queue-now')), findsNothing);
    expect(find.byKey(const Key('queue-next')), findsNothing);
    await teardown(t);
  });

  testWidgets('tapping Next during rest switches exercise and keeps the lock', (
    t,
  ) async {
    await pumpShell(t);
    await t.tap(find.byKey(const Key('set-done')));
    await settle(t);
    expect(find.byKey(const Key('rest-panel')), findsOneWidget);
    await t.tap(find.byKey(const Key('queue-next')));
    await settle(t);
    expect(find.text('Squat — set 1 of 3'), findsOneWidget);
    expect(find.byKey(const Key('rest-panel')), findsOneWidget);
    final field = t.widget<TextField>(find.byKey(const Key('weight-field')));
    expect(field.enabled, isFalse);
    await teardown(t);
  });

  testWidgets('expand opens the full queue; a row goes to that exercise', (
    t,
  ) async {
    await RoutineRepo(db).addExercise(routineId, 'c');
    await pumpShell(t);
    for (var i = 0; i < 3; i++) {
      await logSet(t);
    }
    await t.tap(find.byKey(const Key('queue-expand')));
    await t.pumpAndSettle();
    final sheet = find.byKey(const Key('queue-sheet'));
    for (final name in ['Bench Press', 'Squat', 'Deadlift']) {
      expect(
        find.descendant(of: sheet, matching: find.text(name)),
        findsOneWidget,
      );
    }
    // Only Bench Press is finished.
    expect(
      find.descendant(of: sheet, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('queue-row-0')));
    await settle(t);
    expect(find.byKey(const Key('queue-sheet')), findsNothing);
    expect(find.text('Bench Press — all 3 sets done'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('the group label shows above the first exercise of a block', (
    t,
  ) async {
    final repo = RoutineRepo(db);
    final warm = await repo.create('Warm-up');
    await repo.addExercise(warm, 'c');
    await repo.addBlock(routineId, warm);
    await pumpShell(t);
    await t.tap(find.byKey(const Key('queue-expand')));
    await t.pumpAndSettle();
    final sheet = find.byKey(const Key('queue-sheet'));
    // Bench Press, Squat, then the block's Deadlift under one group label.
    expect(
      find.descendant(of: sheet, matching: find.text('Warm-up')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('queue-group-2')), findsOneWidget);
    expect(find.byKey(const Key('queue-group-0')), findsNothing);
    await teardown(t);
  });

  testWidgets('strip shows the routine colour dot on both cards', (t) async {
    await pumpShell(t);
    for (final key in ['queue-now-dot', 'queue-next-dot']) {
      final dot = t.widget<Container>(
        find.descendant(
          of: find.byKey(Key(key)),
          matching: find.byType(Container),
        ),
      );
      expect((dot.decoration! as BoxDecoration).color, routineColors[0]);
    }
    await teardown(t);
  });
}
