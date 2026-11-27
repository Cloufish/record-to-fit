import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/reminder_facts.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';

WorkoutSet _set({double? kg, int? reps, int? seconds, bool warmup = false}) =>
    WorkoutSet(
      id: 0,
      workoutId: 0,
      exerciseId: 'x',
      exerciseOrder: 0,
      setIndex: 0,
      setType: SetType.weightReps,
      weightKg: kg,
      reps: reps,
      seconds: seconds,
      isWarmup: warmup,
      completedAt: DateTime(2026, 1, 1),
    );

void main() {
  group('phraseBestSet', () {
    test('per set type', () {
      expect(
        phraseBestSet('Bench Press', SetType.weightReps, [
          _set(kg: 60, reps: 10),
          _set(kg: 80, reps: 8),
          _set(kg: 100, reps: 1, warmup: true),
        ], WeightUnit.kg),
        'Bench Press 80 kg × 8',
      );
      expect(
        phraseBestSet('Pull-up', SetType.bodyweightReps, [
          _set(reps: 10),
          _set(reps: 12),
        ], WeightUnit.kg),
        'Pull-up 12 reps',
      );
      expect(
        phraseBestSet('Pull-up', SetType.bodyweightReps, [
          _set(reps: 12),
          _set(kg: 10, reps: 6),
        ], WeightUnit.kg),
        'Pull-up +10 kg × 6',
      );
      expect(
        phraseBestSet('Plank', SetType.timed, [
          _set(seconds: 45),
          _set(seconds: 60),
        ], WeightUnit.kg),
        'Plank 1:00',
      );
      expect(phraseBestSet('Plank', SetType.timed, [], WeightUnit.kg), isNull);
    });

    test('uses the owner unit', () {
      expect(
        phraseBestSet('Squat', SetType.weightReps, [
          _set(kg: 100, reps: 5),
        ], WeightUnit.lb),
        'Squat 220.5 lb × 5',
      );
    });
  });

  group('loader', () {
    late AppDatabase db;
    final now = DateTime(2026, 11, 20, 9);
    late WorkoutRepo workouts;
    late PlanRepo plan;
    late RoutineRepo routines;
    late SettingsRepo settings;

    Future<void> addExercise(String id, String name, String muscle) => db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: id,
            name: name,
            category: 'strength',
            primaryMuscles: [muscle],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );

    Future<int> finishedWorkout(
      DateTime at,
      String ex,
      double kg,
      int reps,
    ) async {
      final id = await db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              startedAt: at,
              finishedAt: Value(at.add(const Duration(hours: 1))),
            ),
          );
      await db
          .into(db.workoutSets)
          .insert(
            WorkoutSetsCompanion.insert(
              workoutId: id,
              exerciseId: ex,
              exerciseOrder: 0,
              setIndex: 0,
              setType: SetType.weightReps,
              weightKg: Value(kg),
              reps: Value(reps),
              completedAt: at,
            ),
          );
      return id;
    }

    setUp(() async {
      db = AppDatabase.forTesting();
      workouts = WorkoutRepo(db, now: () => now);
      plan = PlanRepo(db, () => DateTime(2026, 11, 1));
      routines = RoutineRepo(db);
      settings = SettingsRepo(db);
      await addExercise('bench', 'Bench Press', 'chest');
      await addExercise('ham', 'Leg Curl', 'hamstrings');
    });
    tearDown(() => db.close());

    test('routine, last best set, neglected group, gap and PR', () async {
      final rid = await routines.create('Push Day');
      await routines.addExercise(rid, 'bench');
      // Planned every day from Nov 1.
      await plan.setWeeklyPattern({
        for (var w = DateTime.monday; w <= DateTime.sunday; w++)
          w: PatternDay(planned: true, routineId: rid),
      });
      await finishedWorkout(DateTime(2026, 11, 2, 10), 'ham', 40, 10);
      await finishedWorkout(DateTime(2026, 11, 10, 10), 'bench', 70, 8);
      await finishedWorkout(DateTime(2026, 11, 18, 10), 'bench', 80, 8);

      final f = await factsFor(
        DateTime(2026, 11, 21),
        plan: plan,
        workouts: workouts,
        routines: routines,
        settings: settings,
        now: now,
      );
      expect(f.routineName, 'Push Day');
      expect(f.lastBestSet, 'Bench Press 80 kg × 8');
      expect(f.neglectedGroup, 'Hamstrings');
      expect(f.neglectedDays, 19);
      expect(f.daysSinceLastWorkout, 3);
      expect(f.recentPr, 'Bench Press 80 kg × 8');
      // Missed days in between (assuming no more workouts) break the streak.
      expect(f.streak, 0);
      expect(f.nextMilestone, 5);
    });

    test('a deleted routine leaves no routine facts', () async {
      final rid = await routines.create('Gone');
      await plan.setWeeklyPattern({
        for (var w = DateTime.monday; w <= DateTime.sunday; w++)
          w: PatternDay(planned: true, routineId: rid),
      });
      await routines.delete(rid);
      final f = await factsFor(
        DateTime(2026, 11, 21),
        plan: plan,
        workouts: workouts,
        routines: routines,
        settings: settings,
        now: now,
      );
      expect(f.routineName, isNull);
      expect(f.lastBestSet, isNull);
    });

    test('groups with warnings off are never neglected', () async {
      await finishedWorkout(DateTime(2026, 11, 2, 10), 'ham', 40, 10);
      await settings.setThreshold(
        // Hamstrings is the only group this workout trained.
        MuscleGroup.hamstrings,
        null,
      );
      final f = await factsFor(
        DateTime(2026, 11, 21),
        plan: plan,
        workouts: workouts,
        routines: routines,
        settings: settings,
        now: now,
      );
      expect(f.neglectedGroup, isNull);
    });
  });
}
