import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  late AppDatabase db;
  late RoutineRepo repo;

  setUp(() async {
    db = AppDatabase.forTesting();
    repo = RoutineRepo(db);
    for (final (id, type) in [
      ('a', SetType.weightReps),
      ('b', SetType.weightReps),
      ('c', SetType.weightReps),
      ('t', SetType.timed),
    ]) {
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
              setType: type,
              isCustom: false,
            ),
          );
    }
  });
  tearDown(() => db.close());

  test('addExercise uses defaults by set type', () async {
    final r = await repo.create('Push');
    await repo.addExercise(r, 'a');
    await repo.addExercise(r, 't');
    final items = (await repo.get(r)).items;
    final a = items[0].$1;
    expect(a.targetSets, 3);
    expect(a.targetReps, 10);
    expect(a.restSeconds, 90);
    expect(a.targetSeconds, isNull);
    final t = items[1].$1;
    expect(t.targetSeconds, 30);
    expect(t.targetReps, isNull);
    expect(t.position, 1);
  });

  test(
    'addExercise for a cardio exercise defaults to one 10 min set',
    () async {
      await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: 'row',
              name: 'Rowing',
              category: 'cardio',
              primaryMuscles: const ['quadriceps'],
              secondaryMuscles: const [],
              instructions: const [],
              images: const [],
              setType: SetType.timed,
              isCustom: false,
            ),
          );
      final r = await repo.create('Cardio');
      await repo.addExercise(r, 'row');
      final i = (await repo.get(r)).items.single.$1;
      expect(i.targetSets, 1);
      expect(i.targetSeconds, 600);
      expect(i.restSeconds, 60);
      expect(i.targetReps, isNull);
    },
  );

  test('create assigns increasing sortOrder', () async {
    final r1 = await repo.create('One');
    final r2 = await repo.create('Two');
    final all = await repo.watchAll().first;
    expect(all.map((r) => r.routine.id), [r1, r2]);
    expect(all[1].routine.sortOrder, greaterThan(all[0].routine.sortOrder));
  });

  test('reorder persists positions', () async {
    final r = await repo.create('Push');
    await repo.addExercise(r, 'a');
    await repo.addExercise(r, 'b');
    await repo.addExercise(r, 'c');
    final lines = linesOf(await repo.get(r));
    await repo.reorder(r, [lines[2], lines[0], lines[1]]);
    final after = (await repo.get(r)).items.map((i) => i.$2.id).toList();
    expect(after, ['c', 'a', 'b']);
  });

  group('blocks', () {
    Future<List<String>> order(int id) async => [
      for (final l in linesOf(await repo.get(id)))
        switch (l) {
          ExerciseLine(:final exercise) => exercise.id,
          BlockLine(:final linked) => '[${linked.routine.name}]',
        },
    ];

    test(
      'addBlock appends after exercises and loads the linked routine',
      () async {
        final push = await repo.create('Push');
        final warm = await repo.create('Warm-up');
        await repo.addExercise(warm, 'c');
        await repo.addExercise(push, 'a');
        await repo.addBlock(push, warm);
        await repo.addExercise(push, 'b');
        expect(await order(push), ['a', '[Warm-up]', 'b']);
        final got = await repo.get(push);
        expect(got.blocks.single.$2.items.single.$2.id, 'c');
        expect(got.blocks.single.$2.blocks, isEmpty);
        expect((await repo.watchAll().first).first.blocks, hasLength(1));
      },
    );

    test('addBlock throws for a self-link, a duplicate and depth', () async {
      final a = await repo.create('A');
      final b = await repo.create('B');
      final c = await repo.create('C');
      expect(() => repo.addBlock(a, a), throwsArgumentError);
      await repo.addBlock(a, b);
      expect(() => repo.addBlock(a, b), throwsArgumentError);
      // A has blocks, so it cannot be a block; B is a block, so it can't
      // gain blocks.
      expect(() => repo.addBlock(c, a), throwsArgumentError);
      expect(() => repo.addBlock(b, c), throwsArgumentError);
      expect(() => repo.addBlock(b, a), throwsArgumentError);
      expect((await repo.get(a)).blocks, hasLength(1));
      expect((await repo.get(b)).blocks, isEmpty);
      expect((await repo.get(c)).blocks, isEmpty);
    });

    test(
      'reorder keeps the merged order across exercises and blocks',
      () async {
        final push = await repo.create('Push');
        final warm = await repo.create('Warm-up');
        final cool = await repo.create('Cool-down');
        await repo.addExercise(push, 'a');
        await repo.addBlock(push, warm);
        await repo.addExercise(push, 'b');
        await repo.addBlock(push, cool);
        expect(await order(push), ['a', '[Warm-up]', 'b', '[Cool-down]']);
        final lines = linesOf(await repo.get(push));
        await repo.reorder(push, [lines[3], lines[1], lines[0], lines[2]]);
        expect(await order(push), ['[Cool-down]', '[Warm-up]', 'a', 'b']);
        // A new exercise lands after every existing line.
        await repo.addExercise(push, 'c');
        expect(await order(push), ['[Cool-down]', '[Warm-up]', 'a', 'b', 'c']);
      },
    );

    test('removeBlock and parentsOf', () async {
      final push = await repo.create('Push');
      final pull = await repo.create('Pull');
      final warm = await repo.create('Warm-up');
      await repo.addBlock(pull, warm);
      await repo.addBlock(push, warm);
      expect((await repo.parentsOf(warm)).map((r) => r.name), ['Push', 'Pull']);
      expect(await repo.parentsOf(push), isEmpty);
      await repo.removeBlock((await repo.get(push)).blocks.single.$1.id);
      expect((await repo.parentsOf(warm)).map((r) => r.name), ['Pull']);
      // After removal the routine may take blocks again.
      expect(await repo.get(push).then((r) => r.blocks), isEmpty);
    });

    test('deleting a linked routine keeps the parents other lines', () async {
      final push = await repo.create('Push');
      final pull = await repo.create('Pull');
      final warm = await repo.create('Warm-up');
      await repo.addExercise(push, 'a');
      await repo.addBlock(push, warm);
      await repo.addExercise(pull, 'b');
      await repo.addBlock(pull, warm);
      await repo.delete(warm);
      expect(await order(push), ['a']);
      expect(await order(pull), ['b']);
    });
  });

  test('removeItem, updateItem, rename, setTimesPerWeek', () async {
    final r = await repo.create('Push');
    await repo.addExercise(r, 'a');
    final item = (await repo.get(r)).items.single.$1;
    await repo.updateItem(
      RoutineExercisesCompanion(id: Value(item.id), targetSets: const Value(5)),
    );
    expect((await repo.get(r)).items.single.$1.targetSets, 5);
    await repo.rename(r, 'Pull');
    await repo.setTimesPerWeek(r, 3);
    final got = await repo.get(r);
    expect(got.routine.name, 'Pull');
    expect(got.routine.timesPerWeek, 3);
    await repo.removeItem(item.id);
    expect((await repo.get(r)).items, isEmpty);
  });

  test('deleting routine keeps its past workouts', () async {
    final r = await repo.create('Push');
    await repo.addExercise(r, 'a');
    final w = await db
        .into(db.workouts)
        .insert(
          WorkoutsCompanion.insert(
            routineId: Value(r),
            routineName: const Value('Push'),
            startedAt: DateTime(2026, 1, 1),
          ),
        );
    await repo.delete(r);
    final workout = await (db.select(
      db.workouts,
    )..where((x) => x.id.equals(w))).getSingle();
    expect(workout.routineId, isNull);
    expect(workout.routineName, 'Push');
    expect(await db.select(db.routineExercises).get(), isEmpty);
  });

  test('containsExercise true after addExercise, false otherwise', () async {
    final r = await repo.create('Push');
    expect(await repo.containsExercise(r, 'a'), isFalse);
    await repo.addExercise(r, 'a');
    expect(await repo.containsExercise(r, 'a'), isTrue);
    expect(await repo.containsExercise(r, 'b'), isFalse);
    final other = await repo.create('Legs');
    expect(await repo.containsExercise(other, 'a'), isFalse);
  });

  test('updateItems writes every companion', () async {
    final r = await repo.create('Push');
    final i1 = await repo.addExercise(r, 'a');
    final i2 = await repo.addExercise(r, 'b');
    await repo.updateItems([
      RoutineExercisesCompanion(id: Value(i1), restSeconds: const Value(120)),
      RoutineExercisesCompanion(id: Value(i2), restSeconds: const Value(45)),
    ]);
    final items = (await repo.get(r)).items.map((e) => e.$1).toList();
    expect([for (final i in items) i.restSeconds], [120, 45]);
  });
}
