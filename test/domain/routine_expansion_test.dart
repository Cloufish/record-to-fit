import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/estimate_service.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/prefill.dart';
import 'package:record_to_fit/domain/routine_expansion.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/workout_session.dart';

void main() {
  late AppDatabase db;
  late RoutineRepo repo;
  late int push;
  late int warm;
  late int cool;
  final clock = DateTime(2026, 3, 1, 10);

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

  Future<String?> snapshotOf(int workoutId) =>
      SettingsRepo(db).expansionFor(workoutId);

  setUp(() async {
    db = AppDatabase.forTesting();
    for (final id in ['a', 'b', 'c', 'd']) {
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
    repo = RoutineRepo(db);
    push = await repo.create('Push');
    warm = await repo.create('Warm-up');
    cool = await repo.create('Cool-down');
    // Warm-up(a, b), Push own c, Cool-down(d); Push = warm, c, cool.
    await repo.addExercise(warm, 'a');
    await repo.addExercise(warm, 'b');
    await repo.addExercise(cool, 'd');
    await repo.addBlock(push, warm);
    await repo.addExercise(push, 'c');
    await repo.addBlock(push, cool);
  });
  tearDown(() => db.close());

  test(
    'expands Warm-up(2) + own + Cool-down(1) in order with groups',
    () async {
      final items = expandRoutine(await repo.get(push));
      expect([for (final i in items) i.exerciseId], ['a', 'b', 'c', 'd']);
      expect(
        [for (final i in items) i.group],
        ['Warm-up', 'Warm-up', null, 'Cool-down'],
      );
    },
  );

  test('a block line keeps its own routine line set type', () async {
    final w = await repo.get(warm);
    await repo.updateItem(
      RoutineExercisesCompanion(
        id: Value(w.items.first.$1.id),
        setType: const Value(SetType.timed),
      ),
    );
    final items = expandRoutine(await repo.get(push));
    expect(items.first.setType, SetType.timed);
    expect(items[1].setType, SetType.weightReps);
  });

  test('json round-trips and malformed input reads as no snapshot', () async {
    final items = expandRoutine(await repo.get(push));
    final back = decodeExpansion(encodeExpansion(items))!;
    expect(back.map((i) => i.toJson()), items.map((i) => i.toJson()));
    expect(decodeExpansion('not json'), isNull);
    expect(decodeExpansion(null), isNull);
  });

  test(
    'linesOf breaks position ties: exercise before block, then id',
    () async {
      final r = await repo.get(push);
      final lines = linesOf(
        RoutineWithItems(
          r.routine,
          [for (final (i, e) in r.items) (i.copyWith(position: 0), e)],
          [for (final (b, l) in r.blocks) (b.copyWith(position: 0), l)],
        ),
      );
      expect(lines.first, isA<ExerciseLine>());
      final blockIds = [
        for (final l in lines)
          if (l is BlockLine) l.block.id,
      ];
      expect(blockIds, [...blockIds]..sort());
    },
  );

  test('the estimate includes the block sets and all changeovers', () async {
    final r = await repo.get(push);
    const setSeconds = 40;
    // 4 default rep items (3 sets, rest 90), minus the last rest, 3 changeovers.
    const expected = 4 * (3 * setSeconds + 3 * 90) - 90 + 60 * 3;
    expect(routineBaseSeconds(r, setSeconds), expected);
    final ownOnly = RoutineWithItems(r.routine, r.items);
    expect(routineBaseSeconds(ownOnly, setSeconds), isNot(expected));
    expect(expandedExerciseCount(r), 4);
    expect(expandedSetCount(r), 12);
  });

  test(
    'start stores the snapshot and the estimate from the expansion',
    () async {
      final c = container();
      await c.read(workoutSessionProvider.notifier).startFromRoutine(push);
      final st = c.read(workoutSessionProvider);
      expect(
        [for (final e in st.exercises) e.exercise.id],
        ['a', 'b', 'c', 'd'],
      );
      expect(
        [for (final e in st.exercises) e.group],
        ['Warm-up', 'Warm-up', null, 'Cool-down'],
      );
      expect(await snapshotOf(st.workoutId!), isNotNull);
      final setSeconds = await SettingsRepo(db).setSeconds();
      final snap =
          await (db.select(db.settings)..where(
                (x) =>
                    x.key.equals(SettingsRepo.estimateSnapKey(st.workoutId!)),
              ))
              .getSingle();
      expect(
        int.parse(snap.value),
        routineBaseSeconds(await repo.get(push), setSeconds),
      );
    },
  );

  test(
    'resume after the warm-up was edited still matches the logged sets',
    () async {
      final c1 = container();
      final s1 = c1.read(workoutSessionProvider.notifier);
      await s1.startFromRoutine(push);
      const v = SetValues(weightKg: 20, reps: 10);
      for (var i = 0; i < 4; i++) {
        await s1.completeSet(v); // 3 sets of a, then 1 of b
      }
      // Edit the warm-up mid-workout: drop its first exercise.
      await repo.removeItem((await repo.get(warm)).items.first.$1.id);

      final c2 = container();
      final id = (await WorkoutRepo(db).unfinished())!.id;
      await c2.read(workoutSessionProvider.notifier).resume(id);
      final st = c2.read(workoutSessionProvider);
      expect(
        [for (final e in st.exercises) e.exercise.id],
        ['a', 'b', 'c', 'd'],
      );
      expect(st.exercises[0].done.length, 3);
      expect(st.exercises[1].done.length, 1);
      expect(st.exercises[0].group, 'Warm-up');
      expect(st.current!.exercise.id, 'b');
    },
  );

  test(
    'a workout without a snapshot resumes from the routine as today',
    () async {
      final c1 = container();
      await c1.read(workoutSessionProvider.notifier).startFromRoutine(push);
      final id = (await WorkoutRepo(db).unfinished())!.id;
      await SettingsRepo(db).clearExpansion(id);
      final c2 = container();
      await c2.read(workoutSessionProvider.notifier).resume(id);
      final st = c2.read(workoutSessionProvider);
      // Today's path: the routine's own lines only.
      expect([for (final e in st.exercises) e.exercise.id], ['c']);
      expect(st.exercises.single.group, isNull);
    },
  );

  test('finish and discard delete the snapshot', () async {
    final c = container();
    final s = c.read(workoutSessionProvider.notifier);
    await s.startFromRoutine(push);
    final id = c.read(workoutSessionProvider).workoutId!;
    await s.completeSet(const SetValues(weightKg: 20, reps: 10));
    await s.finish();
    expect(await snapshotOf(id), isNull);

    await s.startFromRoutine(push);
    final id2 = c.read(workoutSessionProvider).workoutId!;
    expect(await snapshotOf(id2), isNotNull);
    await s.discard();
    expect(await snapshotOf(id2), isNull);
  });
}
