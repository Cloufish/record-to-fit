import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/ai_export.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:yaml/yaml.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = AppDatabase.forTesting();
    for (final (id, name, type, custom) in [
      ('bench', 'Bench Press', SetType.weightReps, false),
      ('plank', 'Plank', SetType.timed, false),
      ('unused', 'Unused Lift', SetType.weightReps, false),
      ('mine', 'My Move', SetType.bodyweightReps, true),
    ]) {
      await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: id,
              name: name,
              category: 'strength',
              primaryMuscles: const ['chest'],
              secondaryMuscles: const [],
              instructions: const [],
              images: const [],
              setType: type,
              isCustom: custom,
            ),
          );
    }
  });
  tearDown(() => db.close());

  test(
    'exports routines, finished workouts with sets and used exercises',
    () async {
      final repo = RoutineRepo(db);
      final push = await repo.create('Push');
      final item = await repo.addExercise(push, 'bench');
      await repo.updateItem(
        RoutineExercisesCompanion(
          id: Value(item),
          targetReps: const Value(8),
          targetWeightKg: const Value(60),
          restSeconds: const Value(120),
        ),
      );
      await repo.addExercise(push, 'plank');

      final start = DateTime(2026, 12, 1, 18);
      final w = await db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              startedAt: start,
              finishedAt: Value(start.add(const Duration(minutes: 50))),
              routineId: Value(push),
              routineName: const Value('Push'),
            ),
          );
      // An unfinished workout is left out.
      await db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(startedAt: DateTime(2026, 12, 2, 18)),
          );
      Future<void> set(
        int order,
        int idx,
        String ex, {
        double? kg,
        int? reps,
        int? secs,
        bool warmup = false,
        double? rpe,
      }) => db
          .into(db.workoutSets)
          .insert(
            WorkoutSetsCompanion.insert(
              workoutId: w,
              exerciseId: ex,
              exerciseOrder: order,
              setIndex: idx,
              setType: secs == null ? SetType.weightReps : SetType.timed,
              weightKg: Value(kg),
              reps: Value(reps),
              seconds: Value(secs),
              isWarmup: Value(warmup),
              rpe: Value(rpe),
              completedAt: start,
            ),
          );
      await set(0, 0, 'bench', kg: 40, reps: 10, warmup: true);
      await set(0, 1, 'bench', kg: 60, reps: 8, rpe: 8.5);
      await set(1, 0, 'plank', secs: 45);

      final text = await buildAiExport(db, now: DateTime(2026, 12, 20, 9));
      final y = loadYaml(text) as YamlMap;

      expect(y['exported_at'], '2026-12-20 09:00');
      expect(y['summary']['finished_workouts'], 1);
      final routine = (y['routines'] as YamlList).single as YamlMap;
      expect(routine['name'], 'Push');
      final lines = routine['lines'] as YamlList;
      expect(Map.of(lines[0] as YamlMap), {
        'exercise': 'Bench Press',
        'sets': 3,
        'reps': 8,
        'weight_kg': 60,
        'rest_seconds': 120,
      });
      expect((lines[1] as YamlMap)['seconds_per_set'], isNotNull);
      expect((lines[1] as YamlMap).containsKey('reps'), isFalse);

      final workout = (y['workouts'] as YamlList).single as YamlMap;
      expect(workout['date'], '2026-12-01');
      expect(workout['duration_minutes'], 50);
      expect(workout['routine'], 'Push');
      final exs = workout['exercises'] as YamlList;
      expect((exs[0] as YamlMap)['name'], 'Bench Press');
      final benchSets = (exs[0] as YamlMap)['sets'] as YamlList;
      expect(Map.of(benchSets[0] as YamlMap), {
        'warmup': true,
        'weight_kg': 40,
        'reps': 10,
      });
      expect(Map.of(benchSets[1] as YamlMap), {
        'weight_kg': 60,
        'reps': 8,
        'rpe': 8.5,
      });
      expect(Map.of(((exs[1] as YamlMap)['sets'] as YamlList)[0] as YamlMap), {
        'seconds': 45,
      });

      final names = [
        for (final e in y['exercises'] as YamlList) (e as YamlMap)['name'],
      ];
      expect(names, ['Bench Press', 'My Move', 'Plank']);
      expect(y['weekly_plan']['monday'], 'rest');
    },
  );
}
