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

  test('addExercise for a cardio exercise defaults to one 10 min set', () async {
    await db.into(db.exercises).insert(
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
  });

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
    final ids = (await repo.get(r)).items.map((i) => i.$1.id).toList();
    await repo.reorder(r, [ids[2], ids[0], ids[1]]);
    final after = (await repo.get(r)).items.map((i) => i.$2.id).toList();
    expect(after, ['c', 'a', 'b']);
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
}
