import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting());
  tearDown(() => db.close());

  test('fresh db has six default measurement types', () async {
    final types = await (db.select(
      db.measurementTypes,
    )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();
    expect(types.map((t) => t.name), [
      'Body weight',
      'Waist',
      'Chest',
      'Hips',
      'Arms',
      'Thighs',
    ]);
    expect(types.first.isBodyWeight, isTrue);
    expect(types.first.unit, 'kg');
    expect(
      types.skip(1).every((t) => t.unit == 'cm' && !t.isBodyWeight),
      isTrue,
    );
  });

  test('deleting a workout cascades its sets', () async {
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'ex1',
            name: 'Bench',
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    final wid = await db
        .into(db.workouts)
        .insert(WorkoutsCompanion.insert(startedAt: DateTime(2026, 1, 1)));
    for (var i = 0; i < 2; i++) {
      await db
          .into(db.workoutSets)
          .insert(
            WorkoutSetsCompanion.insert(
              workoutId: wid,
              exerciseId: 'ex1',
              exerciseOrder: 0,
              setIndex: i,
              setType: SetType.weightReps,
              weightKg: const Value(50),
              reps: const Value(8),
              completedAt: DateTime(2026, 1, 1),
            ),
          );
    }
    expect(await db.select(db.workoutSets).get(), hasLength(2));
    await (db.delete(db.workouts)..where((w) => w.id.equals(wid))).go();
    expect(await db.select(db.workoutSets).get(), isEmpty);
  });

  test('list columns round-trip through JSON', () async {
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'ex2',
            name: 'Squat',
            category: 'strength',
            primaryMuscles: const ['quadriceps', 'glutes'],
            secondaryMuscles: const ['lower back'],
            instructions: const ['Step "one"', 'Step two'],
            images: const ['asset:a.jpg'],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    final e = await db.select(db.exercises).getSingle();
    expect(e.primaryMuscles, ['quadriceps', 'glutes']);
    expect(e.instructions, ['Step "one"', 'Step two']);
    expect(e.archived, isFalse);
  });
}
