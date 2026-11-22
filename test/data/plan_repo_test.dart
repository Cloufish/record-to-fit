import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  late AppDatabase db;
  late PlanRepo repo;
  late WorkoutRepo workouts;
  late int routineId;
  // Wednesday 2026-11-04.
  final clock = DateTime(2026, 11, 4, 10);

  Map<int, PatternDay> pattern(Set<int> weekdays, {int? routine}) => {
    for (var w = 1; w <= 7; w++)
      w: PatternDay(planned: weekdays.contains(w), routineId: routine),
  };

  setUp(() async {
    db = AppDatabase.forTesting();
    repo = PlanRepo(db, () => clock);
    workouts = WorkoutRepo(db, now: () => clock);
    routineId = await RoutineRepo(db).create('Push');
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
  });
  tearDown(() => db.close());

  Future<void> addSet(int workoutId, {required bool warmup}) => db
      .into(db.workoutSets)
      .insert(
        WorkoutSetsCompanion.insert(
          workoutId: workoutId,
          exerciseId: 'a',
          exerciseOrder: 0,
          setIndex: 0,
          setType: SetType.weightReps,
          weightKg: const Value(50),
          reps: const Value(5),
          isWarmup: Value(warmup),
          completedAt: clock,
        ),
      );

  test('setWeeklyPattern twice on the same day keeps one version', () async {
    await repo.setWeeklyPattern(pattern({1, 3}));
    await repo.setWeeklyPattern(pattern({2}));
    expect(await db.select(db.planVersions).get(), hasLength(1));
    expect(await db.select(db.planVersionDays).get(), hasLength(7));
    final p = await repo.currentPattern();
    expect(p[2]!.planned, isTrue);
    expect(p[1]!.planned, isFalse);
  });

  test('skip uses free skips then non-free', () async {
    await repo.setWeeklyPattern(pattern({1, 2, 3, 4, 5, 6, 7}));
    expect(await repo.skip(DateTime(2026, 11, 10)), isTrue);
    expect(await repo.skip(DateTime(2026, 11, 11)), isTrue);
    expect(await repo.skip(DateTime(2026, 11, 12)), isFalse);
    final o = await (db.select(
      db.dayOverrides,
    )..where((x) => x.date.equalsValue(DateTime(2026, 11, 12)))).getSingle();
    expect(o.freeSkip, isFalse);
    expect(await repo.freeSkipsLeft(DateTime(2026, 11, 20)), 0);
  });

  test('moveDay does not consume a free skip', () async {
    await repo.setWeeklyPattern(pattern({5}, routine: routineId)); // Fridays
    await repo.moveDay(DateTime(2026, 11, 6), DateTime(2026, 11, 7));
    expect(await repo.freeSkipsLeft(DateTime(2026, 11, 7)), 2);
    final days = await repo.planBetween(
      DateTime(2026, 11, 6),
      DateTime(2026, 11, 7),
    );
    expect(days[0].planned, isFalse);
    expect(days[0].neutral, isTrue);
    expect(days[1].planned, isTrue);
    expect(days[1].routineId, routineId);
  });

  test('moveDay rejects past target and already-planned target', () async {
    await repo.setWeeklyPattern(pattern({5, 6}, routine: routineId));
    expect(
      () => repo.moveDay(DateTime(2026, 11, 6), DateTime(2026, 11, 3)),
      throwsArgumentError,
    );
    expect(
      () => repo.moveDay(DateTime(2026, 11, 6), DateTime(2026, 11, 7)),
      throwsArgumentError,
    );
    expect(
      () => repo.moveDay(DateTime(2026, 11, 8), DateTime(2026, 11, 9)),
      throwsArgumentError,
    );
  });

  test('skip rejects past, rest and unplanned days', () async {
    await repo.setWeeklyPattern(pattern({5}, routine: routineId)); // Fridays
    expect(() => repo.skip(DateTime(2026, 11, 3)), throwsArgumentError);
    expect(() => repo.skip(DateTime(2026, 11, 7)), throwsArgumentError);
    expect(await repo.freeSkipsLeft(DateTime(2026, 11, 7)), 2);
    expect(await repo.skip(DateTime(2026, 11, 6)), isTrue);
  });

  test('planOn and clearOverride', () async {
    await repo.planOn(DateTime(2026, 11, 8), routineId);
    var d = (await repo.planBetween(
      DateTime(2026, 11, 8),
      DateTime(2026, 11, 8),
    )).single;
    expect(d.planned, isTrue);
    await repo.clearOverride(DateTime(2026, 11, 8));
    d = (await repo.planBetween(
      DateTime(2026, 11, 8),
      DateTime(2026, 11, 8),
    )).single;
    expect(d.planned, isFalse);
  });

  test('trainedDayCounts ignores warm-up-only workouts', () async {
    final a = await workouts.start();
    await addSet(a, warmup: true);
    final b = await workouts.start();
    await addSet(b, warmup: false);
    await addSet(b, warmup: true);
    final c = await workouts.start();
    final counts = await workouts.trainedDayCounts(
      DateTime(2026, 11, 1),
      DateTime(2026, 11, 30),
    );
    expect(counts, {DateTime(2026, 11, 4): 1});
    expect(c, isNonZero);
    expect(
      await workouts.trainedDayCounts(
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 30),
        excludeWorkoutId: b,
      ),
      isEmpty,
    );
  });
}
