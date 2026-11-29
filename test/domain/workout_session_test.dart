import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/prefill.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/workout_session.dart';

void main() {
  late AppDatabase db;
  late RoutineRepo routines;
  late int routineId;
  var clock = DateTime(2026, 3, 1, 10);

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        workoutClockProvider.overrideWithValue(() => clock),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() async {
    clock = DateTime(2026, 3, 1, 10);
    db = AppDatabase.forTesting();
    for (final id in ['a', 'b', 'c']) {
      await db
          .into(db.exercises)
          .insert(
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
    routineId = await routines.create('Push Day');
    await routines.addExercise(routineId, 'a');
    await routines.addExercise(routineId, 'b');
  });
  tearDown(() => db.close());

  const v = SetValues(weightKg: 60, reps: 8);

  test('resumes unfinished workout after restart', () async {
    final c1 = container();
    final s1 = c1.read(workoutSessionProvider.notifier);
    await s1.startFromRoutine(routineId);
    await s1.completeSet(v);
    await s1.completeSet(v);

    final c2 = container();
    final id = (await WorkoutRepo(db).unfinished())!.id;
    final s2 = c2.read(workoutSessionProvider.notifier);
    await s2.resume(id);
    final st = c2.read(workoutSessionProvider);
    expect(st.exercises.first.done.length, 2);
    expect(st.currentOrder, 0);
    expect(st.currentSetIndex, 2);
  });

  test('skip and extra set', () async {
    final c = container();
    final s = c.read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);
    s.addSet();
    expect(c.read(workoutSessionProvider).exercises[0].plannedSets, 4);
    s.skipExercise();
    expect(c.read(workoutSessionProvider).currentOrder, 1);
  });

  test(
    'completeSet persists, returns rest and advances after last set',
    () async {
      final c = container();
      final s = c.read(workoutSessionProvider.notifier);
      await s.startFromRoutine(routineId);
      for (var i = 0; i < 2; i++) {
        final rest = await s.completeSet(v);
        expect(rest, const Duration(seconds: 90));
        expect(c.read(workoutSessionProvider).currentOrder, 0);
      }
      await s.completeSet(v);
      final st = c.read(workoutSessionProvider);
      expect(st.currentOrder, 1);
      expect(st.currentSetIndex, 0);
      final rows = await WorkoutRepo(db).setsFor(st.workoutId!);
      expect(rows.map((r) => r.setIndex), [0, 1, 2]);
      expect(
        rows.every((r) => r.exerciseOrder == 0 && r.completedAt == clock),
        true,
      );
    },
  );

  test('warm-ups are persisted but do not count toward planned sets', () async {
    final c = container();
    final s = c.read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);
    await s.completeSet(const SetValues(weightKg: 20, reps: 10), warmup: true);
    final st = c.read(workoutSessionProvider);
    expect(st.currentSetIndex, 0);
    expect(st.exercises[0].done.single.isWarmup, true);
    expect(st.currentOrder, 0);
  });

  test('startEmpty then addExercise uses defaults', () async {
    final c = container();
    final s = c.read(workoutSessionProvider.notifier);
    await s.startEmpty();
    expect(c.read(workoutSessionProvider).exercises, isEmpty);
    await s.addExercise('c');
    final e = c.read(workoutSessionProvider).exercises.single;
    expect(e.plannedSets, 3);
    expect(e.restSeconds, 90);
    expect(e.exercise.id, 'c');
  });

  test('goToExercise and finish', () async {
    final c = container();
    final s = c.read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);
    s.goToExercise(1);
    expect(c.read(workoutSessionProvider).currentOrder, 1);
    await s.finish();
    expect(await WorkoutRepo(db).unfinished(), isNull);
  });

  test('resume merges extra logged exercises not in the routine', () async {
    final c1 = container();
    final s1 = c1.read(workoutSessionProvider.notifier);
    await s1.startFromRoutine(routineId);
    await s1.addExercise('c');
    s1.goToExercise(2);
    await s1.completeSet(v);

    final c2 = container();
    final s2 = c2.read(workoutSessionProvider.notifier);
    await s2.resume((await WorkoutRepo(db).unfinished())!.id);
    final st = c2.read(workoutSessionProvider);
    expect(st.exercises.map((e) => e.exercise.id), ['a', 'b', 'c']);
    expect(st.exercises[2].done.length, 1);
    expect(st.currentOrder, 0);
  });

  test('concurrent completeSet calls log exactly one row', () async {
    final c = container();
    final s = c.read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);
    final f1 = s.completeSet(v);
    final f2 = s.completeSet(v);
    await Future.wait([f1, f2]);
    final st = c.read(workoutSessionProvider);
    expect(st.exercises[0].done.length, 1);
    expect(await WorkoutRepo(db).setsFor(st.workoutId!), hasLength(1));
  });

  test('discard deletes the workout and resets the session', () async {
    final c = container();
    final s = c.read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);
    await s.completeSet(v);
    await s.discard();
    expect(c.read(workoutSessionProvider).workoutId, isNull);
    expect(await WorkoutRepo(db).unfinished(), isNull);
  });

  test('undoLastSet deletes the latest set and steps back', () async {
    final c = container();
    final s = c.read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);
    await s.completeSet(v);
    await s.completeSet(v);
    expect(c.read(workoutSessionProvider).currentSetIndex, 2);

    expect(await s.undoLastSet(), isTrue);
    final st = c.read(workoutSessionProvider);
    expect(st.currentSetIndex, 1);
    expect(st.currentOrder, 0);
    expect(await WorkoutRepo(db).setsFor(st.workoutId!), hasLength(1));

    // The next logged set reuses the freed position.
    await s.completeSet(v);
    final rows = await WorkoutRepo(db).setsFor(st.workoutId!);
    expect(rows.map((r) => r.setIndex), [0, 1]);
  });

  test(
    'undoLastSet returns to the previous exercise after it advanced',
    () async {
      final c = container();
      final s = c.read(workoutSessionProvider.notifier);
      await s.startFromRoutine(routineId);
      for (var i = 0; i < 3; i++) {
        await s.completeSet(v);
      }
      expect(c.read(workoutSessionProvider).currentOrder, 1);
      expect(await s.undoLastSet(), isTrue);
      final st = c.read(workoutSessionProvider);
      expect(st.currentOrder, 0);
      expect(st.currentSetIndex, 2);
    },
  );

  test('undoLastSet with nothing logged returns false', () async {
    final c = container();
    final s = c.read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);
    expect(await s.undoLastSet(), isFalse);
  });

  group('nextUnfinishedAfter', () {
    late Exercise ex;
    setUp(() async => ex = (await db.select(db.exercises).get()).first);

    // finished: plannedSets 0 counts as done, 1 as still to do.
    WorkoutSessionState state(List<bool> finished, int current) =>
        WorkoutSessionState(
          currentOrder: current,
          exercises: [
            for (var i = 0; i < finished.length; i++)
              SessionExercise(
                exercise: ex,
                order: i,
                plannedSets: finished[i] ? 0 : 1,
                restSeconds: 60,
              ),
          ],
        );

    test('middle goes to the next one', () {
      expect(nextUnfinishedAfter(state([false, false, false], 1)), 2);
    });
    test('skips finished exercises', () {
      expect(nextUnfinishedAfter(state([false, false, true, false], 1)), 3);
    });
    test('wraps to an earlier unfinished exercise', () {
      expect(nextUnfinishedAfter(state([false, true, false], 2)), 0);
    });
    test('the only unfinished one has no next', () {
      expect(nextUnfinishedAfter(state([true, false, true], 1)), isNull);
    });
    test('all finished has no next', () {
      expect(nextUnfinishedAfter(state([true, true], 0)), isNull);
    });
  });

  test('deleting a set waits for a set being logged', () async {
    final c = container();
    final s = c.read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);
    await s.completeSet(v);
    final first = c.read(workoutSessionProvider).current!.done.single;
    final logging = s.completeSet(v);
    await s.deleteLoggedSet(first);
    await logging;
    final done = c.read(workoutSessionProvider).current!.done;
    expect(done, hasLength(1));
    expect(done.single.setIndex, 0);
    final stored = await WorkoutRepo(db)
        .setsFor(c.read(workoutSessionProvider).workoutId!);
    expect(stored.map((x) => x.setIndex), [0]);
  });
}
