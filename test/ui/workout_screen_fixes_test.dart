import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/app_shell.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/screen_awake.dart';
import 'package:record_to_fit/platform/workout_service.dart';
import 'package:record_to_fit/ui/workout/how_to_card.dart';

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

  Future<void> setRest(int seconds) async {
    final routines = RoutineRepo(db);
    final item = (await routines.get(routineId)).items.first.$1;
    await routines.updateItem(
      RoutineExercisesCompanion(
        id: Value(item.id),
        restSeconds: Value(seconds),
      ),
    );
  }

  setUp(() async {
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
            instructions: const ['Press it'],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    final routines = RoutineRepo(db);
    routineId = await routines.create('Push Day');
    await routines.addExercise(routineId, 'a');
    // Rest 0 s so logging never locks unless a test wants it.
    await setRest(0);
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
    await t.tap(find.text('Start'));
    await settle(t);
  }

  Future<void> teardown(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  Future<void> log(WidgetTester t, String weight, String reps) async {
    await t.enterText(find.byKey(const Key('weight-field')), weight);
    await t.enterText(find.byKey(const Key('reps-field')), reps);
    await t.tap(find.byKey(const Key('set-done')));
    await settle(t);
  }

  String weightText(WidgetTester t) => t
      .widget<TextField>(find.byKey(const Key('weight-field')))
      .controller!
      .text;

  Future<List<WorkoutSet>> rows(WidgetTester t) async =>
      (await t.runAsync(() => db.select(db.workoutSets).get()))!;

  Finder dialogField(String key) => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byKey(Key(key)),
  );

  Future<void> openRow(WidgetTester t, int id) async {
    await t.tap(find.byKey(Key('done-set-$id')));
    await settle(t);
  }

  testWidgets('order: entry and Done, then logged sets, then How-to', (
    t,
  ) async {
    await pumpShell(t);
    await log(t, '80', '8');
    final entryY = t.getTopLeft(find.byKey(const Key('set-done'))).dy;
    final doneY = t.getTopLeft(find.byType(ListTile).first).dy;
    final howToY = t.getTopLeft(find.byType(HowToCard)).dy;
    expect(entryY, lessThan(doneY));
    expect(doneY, lessThan(howToY));
    await teardown(t);
  });

  testWidgets('set 2 is prefilled with the weight edited on set 1', (t) async {
    await pumpShell(t);
    await log(t, '80', '8');
    expect(weightText(t), '80');
    final id = (await rows(t)).single.id;
    await openRow(t, id);
    await t.enterText(dialogField('weight-field'), '85');
    await t.tap(dialogField('set-done'));
    await settle(t);
    expect(weightText(t), '85');
    await teardown(t);
  });

  testWidgets('progression applies to the first set only', (t) async {
    await t.runAsync(() async {
      final repo = WorkoutRepo(db, now: () => DateTime(2026, 2, 1));
      final w = await repo.start();
      for (var i = 0; i < 3; i++) {
        await repo.logSet(
          WorkoutSetsCompanion.insert(
            workoutId: w,
            exerciseId: 'a',
            exerciseOrder: 0,
            setIndex: i,
            setType: SetType.weightReps,
            weightKg: const Value(80),
            reps: const Value(10),
            completedAt: DateTime(2026, 2, 1),
          ),
        );
      }
      await repo.finish(w);
    });
    await pumpShell(t);
    expect(weightText(t), '82.5');
    expect(find.byKey(const Key('progression-hint')), findsOneWidget);
    await log(t, '80', '8');
    expect(weightText(t), '80');
    expect(find.byKey(const Key('progression-hint')), findsNothing);
    await teardown(t);
  });

  testWidgets('a warm-up weight does not carry to the working set', (t) async {
    await pumpShell(t);
    await t.tap(find.byKey(const Key('warmup-toggle')));
    await t.pump();
    await log(t, '40', '10');
    expect(weightText(t), isNot('40'));
    await teardown(t);
  });

  testWidgets('editing a logged set changes its row', (t) async {
    await pumpShell(t);
    await log(t, '80', '8');
    final id = (await rows(t)).single.id;
    expect(find.text('80 kg × 8'), findsOneWidget);
    await openRow(t, id);
    await t.enterText(dialogField('reps-field'), '9');
    await t.tap(dialogField('set-done'));
    await settle(t);
    expect(find.text('80 kg × 9'), findsOneWidget);
    expect((await rows(t)).single.reps, 9);
    await teardown(t);
  });

  testWidgets('deleting a set removes it and renumbers the rest', (t) async {
    await pumpShell(t);
    await log(t, '80', '8');
    await log(t, '70', '7');
    final first = (await rows(t)).first.id;
    expect(find.text('Set 2'), findsOneWidget);
    await openRow(t, first);
    await t.tap(find.byKey(const Key('delete-logged-set')));
    await settle(t);
    await t.tap(find.byKey(const Key('confirm-delete-set')));
    await settle(t);
    final left = await rows(t);
    expect(left, hasLength(1));
    expect(left.single.setIndex, 0);
    expect(find.text('Set 2'), findsNothing);
    expect(find.text('Set 1'), findsOneWidget);
    expect(find.text('70 kg × 7'), findsOneWidget);
    expect(find.text('Bench Press — set 2 of 3'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('a logged set can be edited during rest', (t) async {
    await setRest(90);
    await pumpShell(t);
    await log(t, '80', '8');
    expect(find.byKey(const Key('rest-panel')), findsOneWidget);
    final setId = (await rows(t)).single.id;
    await openRow(t, setId);
    await t.enterText(dialogField('weight-field'), '82.5');
    await t.tap(dialogField('set-done'));
    await settle(t);
    expect((await rows(t)).single.weightKg, 82.5);
    expect(find.byKey(const Key('rest-panel')), findsOneWidget);
    await teardown(t);
  });

  testWidgets('typed reps survive an edit of a previous set', (t) async {
    await pumpShell(t);
    await log(t, '80', '8');
    final id = (await rows(t)).single.id;
    await t.enterText(find.byKey(const Key('reps-field')), '12');
    await openRow(t, id);
    await t.enterText(dialogField('weight-field'), '85');
    await t.tap(dialogField('set-done'));
    await settle(t);
    expect(weightText(t), '85');
    expect(
      t.widget<TextField>(find.byKey(const Key('reps-field'))).controller!.text,
      '12',
    );
    await teardown(t);
  });

  testWidgets('a typed weight is not replaced by an edit of a previous set', (
    t,
  ) async {
    await pumpShell(t);
    await log(t, '80', '8');
    final id = (await rows(t)).single.id;
    await t.enterText(find.byKey(const Key('weight-field')), '90');
    await openRow(t, id);
    await t.enterText(dialogField('weight-field'), '85');
    await t.tap(dialogField('set-done'));
    await settle(t);
    expect(weightText(t), '90');
    await teardown(t);
  });

  testWidgets('turning a warm-up into a working set advances when finished', (
    t,
  ) async {
    final routines = RoutineRepo(db);
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'b',
            name: 'Squat',
            category: 'strength',
            primaryMuscles: const ['quadriceps'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    await routines.addExercise(routineId, 'b');
    final item = (await routines.get(routineId)).items.first.$1;
    await routines.updateItem(
      RoutineExercisesCompanion(id: Value(item.id), targetSets: const Value(1)),
    );
    await pumpShell(t);
    await t.tap(find.byKey(const Key('warmup-toggle')));
    await t.pump();
    await log(t, '40', '10');
    expect(find.text('Bench Press — set 1 of 1'), findsOneWidget);
    final id = (await rows(t)).single.id;
    await openRow(t, id);
    await t.tap(dialogField('warmup-toggle'));
    await t.pump();
    await t.tap(dialogField('set-done'));
    await settle(t);
    expect(find.text('Squat — set 1 of 3'), findsOneWidget);
    await teardown(t);
  });
}
