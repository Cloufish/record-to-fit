import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/duration_format.dart';
import 'package:record_to_fit/domain/routine_set_type.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/workout_service.dart';
import 'package:record_to_fit/ui/routines/routine_editor_screen.dart';
import 'package:record_to_fit/ui/workout/workout_tab.dart';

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

class _AllGranted implements PermissionChecker {
  @override
  Future<Map<PermissionItem, bool>> checkAll() async => {
    for (final p in PermissionItem.values) p: true,
  };
  @override
  Future<void> request(PermissionItem item) async {}
  @override
  Future<void> acknowledgeColorOs() async {}
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('effective line type', () {
    test('rep types keep their own meaning, a timed exercise maps to reps', () {
      expect(repsTypeFor(SetType.weightReps), SetType.weightReps);
      expect(repsTypeFor(SetType.assisted), SetType.assisted);
      expect(repsTypeFor(SetType.timed), SetType.bodyweightReps);
      // The exercise's own type is stored as "follow the exercise".
      expect(lineTypeToStore(SetType.weightReps, SetType.weightReps), isNull);
      expect(lineTypeToStore(SetType.timed, SetType.weightReps), SetType.timed);
      expect(
        lineTypeToStore(SetType.bodyweightReps, SetType.timed),
        SetType.bodyweightReps,
      );
    });
  });

  late AppDatabase db;
  late int routineId;
  late int itemId;

  setUp(() async {
    db = AppDatabase.forTesting();
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'row',
            name: 'Barbell Row',
            category: 'strength',
            primaryMuscles: const ['middle back'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    final repo = RoutineRepo(db);
    routineId = await repo.create('Pull Day');
    itemId = await repo.addExercise(routineId, 'row');
    await repo.updateItem(
      RoutineExercisesCompanion(
        id: Value(itemId),
        targetReps: const Value(12),
        targetSeconds: const Value(120),
      ),
    );
  });

  Future<void> teardown(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  Future<RoutineExercise> line() async =>
      (await RoutineRepo(db).get(routineId)).items.single.$1;

  Future<void> tapToggle(WidgetTester t, Key key, String label) async {
    await t.tap(
      find.descendant(of: find.byKey(key), matching: find.text(label)),
    );
    await _settle(t);
  }

  testWidgets('routine editor: Seconds then back restores the reps target', (
    t,
  ) async {
    t.view.physicalSize = const Size(800, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(home: RoutineEditorScreen(routineId: routineId)),
      ),
    );
    await _settle(t);
    expect(find.text('3 sets × 12 · rest 1:30'), findsOneWidget);
    final repsEstimate = t.widget<Text>(find.textContaining('≈')).data;

    Future<void> chooseAndSave(String label) async {
      await t.tap(find.text('Barbell Row'));
      await _settle(t);
      await tapToggle(t, const Key('line-type'), label);
      await t.tap(find.text('Save'));
      await _settle(t);
    }

    await chooseAndSave('Seconds');
    var saved = (await t.runAsync(line))!;
    expect(saved.setType, SetType.timed);
    expect(saved.targetSeconds, 120);
    expect(saved.targetReps, 12, reason: 'the reps target stays on the row');
    expect(find.text('3 × ${formatDuration(120)} · rest 1:30'), findsOneWidget);
    expect(
      t.widget<Text>(find.textContaining('≈')).data,
      isNot(repsEstimate),
      reason: 'the estimate follows the effective type',
    );

    await chooseAndSave('Reps');
    saved = (await t.runAsync(line))!;
    expect(saved.setType, isNull, reason: 'back to the exercise own type');
    expect(saved.targetReps, 12);
    expect(saved.targetSeconds, 120);
    expect(find.text('3 sets × 12 · rest 1:30'), findsOneWidget);
    expect(t.widget<Text>(find.textContaining('≈')).data, repsEstimate);
    await teardown(t);
  });

  Future<void> pumpWorkoutTab(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          restAlarmProvider.overrideWithValue(_Alarm()),
          workoutServiceProvider.overrideWithValue(_Service()),
          permissionCheckerProvider.overrideWithValue(_AllGranted()),
        ],
        child: const MaterialApp(home: WorkoutTab()),
      ),
    );
    await _settle(t);
  }

  Future<List<WorkoutSet>> loggedSets() => db.select(db.workoutSets).get();

  String fieldText(WidgetTester t, String key) =>
      t.widget<TextField>(find.byKey(Key(key))).controller!.text;

  testWidgets('a routine line set to Seconds starts the workout timed', (
    t,
  ) async {
    await t.runAsync(
      () => RoutineRepo(db).updateItem(
        RoutineExercisesCompanion(
          id: Value(itemId),
          setType: const Value(SetType.timed),
          targetSeconds: const Value(45),
        ),
      ),
    );
    await pumpWorkoutTab(t);
    await t.tap(find.text('Start'));
    await _settle(t);

    expect(find.byKey(const Key('reps-field')), findsNothing);
    expect(find.byKey(const Key('seconds-field')), findsOneWidget);
    expect(
      fieldText(t, 'seconds-field'),
      '45',
      reason: 'the prefill follows the routine seconds',
    );
    await t.tap(find.byKey(const Key('set-done')));
    await _settle(t);

    final sets = (await t.runAsync(loggedSets))!;
    expect(sets.single.setType, SetType.timed);
    expect(sets.single.seconds, 45);
    await teardown(t);
  });

  testWidgets('the in-workout toggle switches the fields for later sets only', (
    t,
  ) async {
    await pumpWorkoutTab(t);
    await t.tap(find.text('Start'));
    await _settle(t);

    expect(fieldText(t, 'reps-field'), '12');
    await t.tap(find.byKey(const Key('set-done')));
    await _settle(t);
    await t.tap(find.byKey(const Key('rest-skip')));
    await _settle(t);

    await tapToggle(t, const Key('set-type-toggle'), 'Seconds');
    expect(find.byKey(const Key('reps-field')), findsNothing);
    expect(find.byKey(const Key('seconds-field')), findsOneWidget);

    expect(fieldText(t, 'minutes-field'), '2', reason: 'prefill from target');
    await t.enterText(find.byKey(const Key('seconds-field')), '40');
    await t.pump();
    await t.tap(find.byKey(const Key('set-done')));
    await _settle(t);

    final sets = (await t.runAsync(loggedSets))!
      ..sort((a, b) => a.setIndex.compareTo(b.setIndex));
    expect(sets.map((s) => s.setType), [SetType.weightReps, SetType.timed]);
    expect(sets[0].reps, 12, reason: 'a logged set keeps its stored type');
    expect(sets[1].seconds, 160);
    expect(sets[1].reps, isNull);

    final saved = (await t.runAsync(line))!;
    expect(saved.setType, isNull, reason: 'the routine is unchanged');
    expect(saved.targetReps, 12);
    expect(saved.targetSeconds, 120);
    await teardown(t);
  });
}
