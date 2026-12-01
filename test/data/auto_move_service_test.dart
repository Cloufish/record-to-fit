import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/auto_move_service.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/streak.dart';

void main() {
  late AppDatabase db;
  late PlanRepo plan;
  late WorkoutRepo workouts;
  late SettingsRepo settings;
  late AutoMoveService service;
  late int push;
  late int pull;
  var rebuilds = 0;
  // Wednesday 2026-11-04.
  var clock = DateTime(2026, 11, 4, 10);

  Map<int, PatternDay> pattern(Map<int, int> weekdays) => {
    for (var w = 1; w <= 7; w++)
      w: PatternDay(planned: weekdays.containsKey(w), routineId: weekdays[w]),
  };

  setUp(() async {
    clock = DateTime(2026, 11, 4, 10);
    rebuilds = 0;
    db = AppDatabase.forTesting();
    plan = PlanRepo(db, () => clock);
    workouts = WorkoutRepo(db, now: () => clock);
    settings = SettingsRepo(db);
    service = AutoMoveService(
      db: db,
      settings: settings,
      plan: plan,
      workouts: workouts,
      now: () => clock,
      onMoved: () => rebuilds++,
    );
    push = await RoutineRepo(db).create('Push');
    pull = await RoutineRepo(db).create('Pull');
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
    // The plan starts well before today so Monday 2 Nov exists in it.
    final seed = PlanRepo(db, () => DateTime(2026, 10, 1));
    await seed.setWeeklyPattern(pattern({1: push}));
    await settings.setAutoMoveSince(DateTime(2026, 10, 1));
  });
  tearDown(() => db.close());

  Future<void> train(DateTime day) async {
    final saved = clock;
    clock = day;
    final id = await workouts.start();
    clock = saved;
    await db
        .into(db.workoutSets)
        .insert(
          WorkoutSetsCompanion.insert(
            workoutId: id,
            exerciseId: 'a',
            exerciseOrder: 0,
            setIndex: 0,
            setType: SetType.weightReps,
            weightKg: const Value(50),
            reps: const Value(5),
            isWarmup: const Value(false),
            completedAt: day,
          ),
        );
  }

  Future<void> trainMonday() => train(DateTime(2026, 10, 26, 10));

  test('a miss moves to today, marks the target, and is idempotent', () async {
    await trainMonday();
    final moves = await service.runIfDue();
    expect(moves, hasLength(1));
    expect(moves.single.from, DateTime(2026, 11, 2));
    expect(moves.single.to, DateTime(2026, 11, 4));
    expect(rebuilds, 1);
    final days = await plan.planBetween(
      DateTime(2026, 11, 2),
      DateTime(2026, 11, 4),
    );
    expect(days[0].moved, isTrue);
    expect(days[2].planned, isTrue);
    expect(days[2].routineId, push);
    expect(await plan.autoTargets(), {DateTime(2026, 11, 4)});
    expect(await service.runIfDue(), isEmpty);
    clock = DateTime(2026, 11, 4, 20);
    expect(await service.runIfDue(), isEmpty);
    expect(rebuilds, 1);
  });

  test('since is set on first run and old misses do not move', () async {
    await (db.delete(
      db.settings,
    )..where((s) => s.key.equals('automove.since'))).go();
    clock = DateTime(2026, 11, 20, 9);
    expect(await service.runIfDue(), isEmpty);
    expect(await settings.autoMoveSince(), DateTime(2026, 11, 20));
    // Next day: Mon 16 Nov is before since, nothing moves.
    clock = DateTime(2026, 11, 21, 9);
    expect(await service.runIfDue(), isEmpty);
  });

  test('disabled: no moves and lastRun is not written', () async {
    await settings.setAutoMoveEnabled(false);
    expect(await service.runIfDue(), isEmpty);
    expect(await settings.autoMoveLastRun(), isNull);
    // Switching back on restarts the window: the miss from the off
    // period stays missed.
    await settings.setAutoMoveEnabled(true);
    expect(await settings.autoMoveSince(), isNull);
    expect(await service.runIfDue(), isEmpty);
    expect(await settings.autoMoveSince(), DateTime(2026, 11, 4));
  });

  test('an excluded routine does not move; others still do', () async {
    await PlanRepo(
      db,
      () => DateTime(2026, 10, 1),
    ).setWeeklyPattern(pattern({1: push, 7: pull}));
    await settings.setRoutineAutoMove(push, false);
    final moves = await service.runIfDue();
    expect(moves.map((m) => m.routineId), [pull]);
  });

  test('routine auto-move defaults on and the switch persists', () async {
    expect(await settings.autoMoveExcludedRoutines(), isEmpty);
    await settings.setRoutineAutoMove(push, false);
    expect(await settings.autoMoveExcludedRoutines(), {push});
    await settings.setRoutineAutoMove(push, true);
    expect(await settings.autoMoveExcludedRoutines(), isEmpty);
  });

  test('stale exclusion keys of deleted routines are pruned', () async {
    await settings.setRoutineAutoMove(999, false);
    await service.runIfDue();
    expect(await settings.autoMoveExcludedRoutines(), isEmpty);
  });

  test('a manual re-move carries the marker; undo removes it', () async {
    await service.runIfDue();
    await plan.moveDay(DateTime(2026, 11, 4), DateTime(2026, 11, 6));
    expect(await plan.autoTargets(), {DateTime(2026, 11, 6)});
    await plan.clearOverride(DateTime(2026, 11, 6));
    expect(await plan.autoTargets(), isEmpty);
  });

  test('a missed auto target is never auto-moved again', () async {
    await service.runIfDue();
    // Nov 4 target missed; by Friday 6 its grace is over.
    clock = DateTime(2026, 11, 6, 9);
    final moves = await service.runIfDue();
    expect(moves.where((m) => m.from == DateTime(2026, 11, 4)), isEmpty);
  });

  test('the streak stays unbroken after an auto-move', () async {
    await trainMonday();
    await service.runIfDue();
    final r = await loadStreak(plan, workouts, clock);
    expect(r.marks[DateTime(2026, 11, 2)], DayMark.skippedFree);
    expect(r.streak, 1);
  });

  test('concurrent runs move once', () async {
    final results = await Future.wait([service.runIfDue(), service.runIfDue()]);
    expect(results.map((r) => r.length).reduce((a, b) => a + b), 1);
  });
}
