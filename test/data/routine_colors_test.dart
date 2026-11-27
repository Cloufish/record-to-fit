import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  late AppDatabase db;
  late RoutineRepo routines;
  late SettingsRepo settings;

  setUp(() {
    db = AppDatabase.forTesting();
    routines = RoutineRepo(db);
    settings = SettingsRepo(db);
  });
  tearDown(() => db.close());

  test('create persists the next unused colour', () async {
    final a = await routines.create('Push');
    final b = await routines.create('Pull');
    final c = await routines.create('Legs');
    expect(await settings.routineColorIndex(a), 0);
    expect(await settings.routineColorIndex(b), 1);
    expect(await settings.routineColorIndex(c), 2);
    await settings.setRoutineColorIndex(a, 5);
    final d = await routines.create('Core');
    expect(await settings.routineColorIndex(d), 0);
    expect(await settings.watchRoutineColors().first, {a: 5, b: 1, c: 2, d: 0});
  });

  test(
    'routines without a stored colour get one by id order on load',
    () async {
      final a = await db
          .into(db.routines)
          .insert(RoutinesCompanion.insert(name: 'Old A', sortOrder: 0));
      final b = await db
          .into(db.routines)
          .insert(RoutinesCompanion.insert(name: 'Old B', sortOrder: 1));
      await routines.watchAll().first;
      expect(await settings.routineColorIndex(a), 0);
      expect(await settings.routineColorIndex(b), 1);
    },
  );

  test('deleting a routine drops its colour', () async {
    final a = await routines.create('Push');
    await routines.delete(a);
    expect(await settings.routineColorIndex(a), isNull);
  });

  test(
    'trainedDayRoutineIds: first trained workout per day, null if none',
    () async {
      await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: 'a',
              name: 'Ex a',
              category: 'strength',
              primaryMuscles: const ['chest'],
              secondaryMuscles: const [],
              instructions: const [],
              images: const [],
              setType: SetType.weightReps,
              isCustom: false,
            ),
          );
      final r1 = await routines.create('Push');
      final r2 = await routines.create('Pull');
      Future<void> workout(
        DateTime at,
        int? routineId, {
        bool warmup = false,
      }) async {
        final w = await db
            .into(db.workouts)
            .insert(
              WorkoutsCompanion.insert(
                startedAt: at,
                routineId: Value(routineId),
              ),
            );
        await db
            .into(db.workoutSets)
            .insert(
              WorkoutSetsCompanion.insert(
                workoutId: w,
                exerciseId: 'a',
                exerciseOrder: 0,
                setIndex: 0,
                setType: SetType.weightReps,
                reps: const Value(5),
                isWarmup: Value(warmup),
                completedAt: at,
              ),
            );
      }

      await workout(DateTime(2026, 11, 3, 18), r2);
      await workout(DateTime(2026, 11, 3, 8), r1);
      await workout(DateTime(2026, 11, 4, 8), null);
      await workout(DateTime(2026, 11, 5, 8), r1, warmup: true);
      final repo = WorkoutRepo(db);
      final map = await repo.trainedDayRoutineIds(
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 30),
      );
      expect(map, {DateTime(2026, 11, 3): r1, DateTime(2026, 11, 4): null});
    },
  );

  test(
    'ensureRoutineColors fills only missing colours, idempotently',
    () async {
      final a = await db
          .into(db.routines)
          .insert(RoutinesCompanion.insert(name: 'Old A', sortOrder: 0));
      final b = await db
          .into(db.routines)
          .insert(RoutinesCompanion.insert(name: 'Old B', sortOrder: 1));
      await settings.setRoutineColorIndex(a, 5);
      await routines.ensureRoutineColors();
      await routines.ensureRoutineColors();
      expect(await settings.routineColorIndex(a), 5);
      expect(await settings.routineColorIndex(b), 0);
    },
  );

  test('a list reload keeps a manually chosen colour', () async {
    final a = await routines.create('Push');
    final b = await routines.create('Pull');
    await settings.setRoutineColorIndex(a, 6);
    await routines.watchAll().first;
    expect(await settings.routineColorIndex(a), 6);
    expect(await settings.routineColorIndex(b), 1);
  });
}
