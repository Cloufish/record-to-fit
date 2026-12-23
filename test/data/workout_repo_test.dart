import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  late AppDatabase db;
  late RoutineRepo routines;
  late WorkoutRepo repo;
  var clock = DateTime(2026, 3, 1, 10);

  WorkoutSetsCompanion set(int wid, String ex, int idx, double w, int reps) =>
      WorkoutSetsCompanion.insert(
        workoutId: wid,
        exerciseId: ex,
        exerciseOrder: 0,
        setIndex: idx,
        setType: SetType.weightReps,
        weightKg: Value(w),
        reps: Value(reps),
        completedAt: clock,
      );

  setUp(() async {
    clock = DateTime(2026, 3, 1, 10);
    db = AppDatabase.forTesting();
    for (final id in ['a', 'b', 'c']) {
      await db.into(db.exercises).insert(
        ExercisesCompanion.insert(
          id: id,
          name: 'Ex $id',
          category: 'strength',
          primaryMuscles: const ['chest'],
          secondaryMuscles: const [],
          instructions: const [],
          images: const [],
          setType: SetType.weightReps,
          isCustom: false,
        ),
      );
    }
    routines = RoutineRepo(db);
    repo = WorkoutRepo(db, now: () => clock);
  });
  tearDown(() => db.close());

  test('finished workout keeps routine name after rename', () async {
    final r = await routines.create('Push Day');
    final w = await repo.start(routineId: r);
    await repo.finish(w);
    await routines.rename(r, 'Push A');
    final history = await repo.watchHistory().first;
    expect(history.single.routineName, 'Push Day');
    expect(history.single.finishedAt, isNotNull);
  });

  test('unfinished returns the open workout; finish and discard close it', () async {
    expect(await repo.unfinished(), isNull);
    final w = await repo.start();
    expect((await repo.unfinished())!.id, w);
    await repo.finish(w);
    expect(await repo.unfinished(), isNull);
    final w2 = await repo.start();
    await repo.logSet(set(w2, 'a', 0, 50, 5));
    await repo.discard(w2);
    expect(await repo.unfinished(), isNull);
    expect(await repo.setsFor(w2), isEmpty);
  });

  test('lastSessionSets ignores the current unfinished workout', () async {
    final w1 = await repo.start();
    await repo.logSet(set(w1, 'a', 0, 80, 8));
    await repo.logSet(set(w1, 'a', 1, 80, 7));
    clock = clock.add(const Duration(days: 1));
    await repo.finish(w1);
    clock = clock.add(const Duration(days: 1));
    final w2 = await repo.start();
    await repo.logSet(set(w2, 'a', 0, 90, 5));
    final last = await repo.lastSessionSets('a', excludeWorkoutId: w2);
    expect(last.map((s) => s.reps), [8, 7]);
    // even without exclude, only finished workouts count
    expect((await repo.lastSessionSets('a')).map((s) => s.reps), [8, 7]);
    expect(await repo.lastSessionSets('b'), isEmpty);
  });

  test('update and delete set', () async {
    final w = await repo.start();
    final id = await repo.logSet(set(w, 'a', 0, 50, 5));
    await repo.updateSet(
      WorkoutSetsCompanion(id: Value(id), reps: const Value(6)),
    );
    expect((await repo.setsFor(w)).single.reps, 6);
    await repo.deleteSet(id);
    expect(await repo.setsFor(w), isEmpty);
  });

  test('setsBetween returns sets with exercises in range', () async {
    final w = await repo.start();
    await repo.logSet(set(w, 'a', 0, 50, 5));
    final rows = await repo.setsBetween(
      DateTime(2026, 2, 28),
      DateTime(2026, 3, 2),
    );
    expect(rows.single.$2.id, 'a');
    expect(
      await repo.setsBetween(DateTime(2026, 4, 1), DateTime(2026, 4, 2)),
      isEmpty,
    );
  });

  test('sessionsForExercise lists finished sessions ascending', () async {
    final w1 = await repo.start();
    await repo.logSet(set(w1, 'a', 0, 50, 5));
    await repo.finish(w1);
    clock = clock.add(const Duration(days: 2));
    final w2 = await repo.start();
    await repo.logSet(set(w2, 'a', 0, 60, 5));
    await repo.finish(w2);
    clock = clock.add(const Duration(days: 2));
    final w3 = await repo.start(); // unfinished, excluded
    await repo.logSet(set(w3, 'a', 0, 70, 5));
    final sessions = await repo.sessionsForExercise('a');
    expect(sessions.length, 2);
    expect(sessions[0].$1, DateTime(2026, 3, 1, 10));
    expect(sessions[0].$2.single.weightKg, 50);
    expect(sessions[1].$2.single.weightKg, 60);
  });

  test('moveWorkout shifts start, finish and sets to the new day', () async {
    final id = await repo.start();
    await repo.logSet(set(id, 'a', 0, 50, 5));
    clock = DateTime(2026, 3, 1, 11);
    await repo.finish(id);
    await repo.moveWorkout(id, DateTime(2026, 2, 27, 23, 59));
    final w = (await repo.watchHistory().first).single;
    expect(w.startedAt, DateTime(2026, 2, 27, 10));
    expect(w.finishedAt, DateTime(2026, 2, 27, 11));
    expect((await repo.setsFor(id)).single.completedAt, DateTime(2026, 2, 27, 10));
  });

  group('usageCounts', () {
    final since = DateTime(2026, 1, 1);

    Future<int> workoutAt(DateTime at) async {
      clock = at;
      final w = await repo.start();
      await repo.finish(w);
      return w;
    }

    Future<void> addSet(int w, String ex, {bool warmup = false}) => db
        .into(db.workoutSets)
        .insert(
          WorkoutSetsCompanion.insert(
            workoutId: w,
            exerciseId: ex,
            exerciseOrder: 0,
            setIndex: 0,
            setType: SetType.weightReps,
            isWarmup: Value(warmup),
            completedAt: clock,
          ),
        );

    test('counts distinct workouts with a working set, not warm-up only',
        () async {
      final w1 = await workoutAt(DateTime(2026, 3, 1));
      await addSet(w1, 'a');
      await addSet(w1, 'a');
      await addSet(w1, 'a');
      final w2 = await workoutAt(DateTime(2026, 3, 3));
      await addSet(w2, 'a', warmup: true);
      await addSet(w2, 'b');
      expect(await repo.usageCounts(since: since), {'a': 1, 'b': 1});
    });

    test('ignores workouts before since', () async {
      final old = await workoutAt(DateTime(2025, 11, 1));
      await addSet(old, 'a');
      final recent = await workoutAt(DateTime(2026, 3, 1));
      await addSet(recent, 'a');
      expect(await repo.usageCounts(since: since), {'a': 1});
    });

    test('watchUsageCounts emits updates', () async {
      final w = await workoutAt(DateTime(2026, 3, 1));
      final stream = repo.watchUsageCounts(since: since);
      final next = expectLater(
        stream,
        emitsThrough(equals({'a': 1})),
      );
      await addSet(w, 'a');
      await next;
    });
  });

  test('deleteSetAndRenumber removes the set and closes the gap', () async {
    final w = await repo.start();
    final ids = <int>[];
    for (var i = 0; i < 3; i++) {
      ids.add(await repo.logSet(set(w, 'a', i, 50.0 + i, 5)));
    }
    final other = await repo.logSet(set(w, 'b', 0, 10, 5));
    await repo.deleteSetAndRenumber(w, 'a', ids[0]);
    final sets = await repo.setsFor(w);
    final a = sets.where((s) => s.exerciseId == 'a').toList();
    expect(a.map((s) => s.id), [ids[1], ids[2]]);
    expect(a.map((s) => s.setIndex), [0, 1]);
    expect(sets.firstWhere((s) => s.id == other).setIndex, 0);
  });

  test('working sets per day skip warm-ups and unfinished workouts', () async {
    Future<int> workout(DateTime at, {bool finish = true}) =>
        db.into(db.workouts).insert(
          WorkoutsCompanion.insert(
            startedAt: at,
            finishedAt: Value(finish ? at.add(const Duration(hours: 1)) : null),
          ),
        );

    final a = await workout(DateTime(2026, 3, 2, 7));
    final b = await workout(DateTime(2026, 3, 2, 18));
    final open = await workout(DateTime(2026, 3, 3, 7), finish: false);
    final early = await workout(DateTime(2026, 2, 1, 7));
    await db.batch((x) {
      x.insertAll(db.workoutSets, [
        set(a, 'a', 0, 20, 5).copyWith(isWarmup: const Value(true)),
        set(a, 'a', 1, 40, 5),
        set(a, 'a', 2, 40, 5),
        set(b, 'b', 0, 10, 5),
        set(open, 'a', 0, 10, 5),
        set(early, 'a', 0, 10, 5),
      ]);
    });

    expect(
      await repo.workingSetsPerDay(DateTime(2026, 3, 1), DateTime(2026, 4, 1)),
      {DateTime(2026, 3, 2): 3},
    );
    expect(await repo.firstFinishedWorkoutAt(), DateTime(2026, 2, 1, 7));
  });
}
