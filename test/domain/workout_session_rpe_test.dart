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
  test('completeSet and updateLoggedSet persist rpe', () async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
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
    final routines = RoutineRepo(db);
    final routineId = await routines.create('Push');
    await routines.addExercise(routineId, 'a');
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        workoutClockProvider.overrideWithValue(() => DateTime(2026, 3, 1, 10)),
      ],
    );
    addTearDown(c.dispose);
    final s = c.read(workoutSessionProvider.notifier);
    await s.startFromRoutine(routineId);

    await s.completeSet(const SetValues(weightKg: 60, reps: 8, rpe: 8.5));
    await s.completeSet(const SetValues(weightKg: 60, reps: 8));
    final id = c.read(workoutSessionProvider).workoutId!;
    var rows = await WorkoutRepo(db).setsFor(id);
    expect(rows.map((r) => r.rpe), [8.5, null]);

    final first = c.read(workoutSessionProvider).exercises.first.done.first;
    await s.updateLoggedSet(
      first,
      const SetValues(weightKg: 60, reps: 8, rpe: 9),
      warmup: false,
    );
    rows = await WorkoutRepo(db).setsFor(id);
    expect(rows.map((r) => r.rpe), [9, null]);
  });
}
