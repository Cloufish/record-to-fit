import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/workout/today_card.dart';

void main() {
  final now = DateTime(2026, 12, 24, 12);

  Future<(AppDatabase, int)> seed(WidgetTester t) async {
    final db = AppDatabase.forTesting();
    late int routine;
    await t.runAsync(() async {
      await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: 'bench',
              name: 'Bench Press',
              category: 'strength',
              primaryMuscles: const ['chest'],
              secondaryMuscles: const [],
              instructions: const [],
              images: const [],
              setType: SetType.weightReps,
              isCustom: false,
            ),
          );
      routine = await RoutineRepo(db).create('Home Workout A');
      await RoutineRepo(db).addExercise(routine, 'bench');
    });
    return (db, routine);
  }

  Future<void> pump(WidgetTester t, AppDatabase db) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
          workoutClockProvider.overrideWithValue(() => now),
        ],
        child: const MaterialApp(home: Scaffold(body: TodayCard())),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> done(WidgetTester t, AppDatabase db) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  testWidgets('a routine planned today shows with its Start button', (t) async {
    final (db, routine) = await seed(t);
    await t.runAsync(
      () => PlanRepo(db, () => now).planOn(DateTime(2026, 12, 24), routine),
    );
    await pump(t, db);
    expect(find.text('Home Workout A'), findsOneWidget);
    expect(find.text('1 exercise'), findsOneWidget);
    expect(find.byKey(const Key('today-start')), findsOneWidget);
    await done(t, db);
  });

  testWidgets('nothing planned today: no card', (t) async {
    final (db, _) = await seed(t);
    await pump(t, db);
    expect(find.byKey(const Key('today-card')), findsNothing);
    await done(t, db);
  });

  testWidgets('already trained today: no card', (t) async {
    final (db, routine) = await seed(t);
    await t.runAsync(() async {
      await PlanRepo(db, () => now).planOn(DateTime(2026, 12, 24), routine);
      final start = now.subtract(const Duration(hours: 2));
      final w = await db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              routineId: Value(routine),
              startedAt: start,
              finishedAt: Value(start.add(const Duration(hours: 1))),
            ),
          );
      await db
          .into(db.workoutSets)
          .insert(
            WorkoutSetsCompanion.insert(
              workoutId: w,
              exerciseId: 'bench',
              exerciseOrder: 0,
              setIndex: 0,
              setType: SetType.weightReps,
              weightKg: const Value(60),
              reps: const Value(8),
              completedAt: start.add(const Duration(minutes: 5)),
            ),
          );
    });
    await pump(t, db);
    expect(find.byKey(const Key('today-card')), findsNothing);
    await done(t, db);
  });

  testWidgets('warns when the routine hits a group that needs rest', (t) async {
    final (db, routine) = await seed(t);
    await t.runAsync(() async {
      await PlanRepo(db, () => now).planOn(DateTime(2026, 12, 24), routine);
      final start = now.subtract(const Duration(hours: 18));
      final w = await db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              startedAt: start,
              finishedAt: Value(start.add(const Duration(hours: 1))),
            ),
          );
      for (var i = 0; i < 7; i++) {
        await db
            .into(db.workoutSets)
            .insert(
              WorkoutSetsCompanion.insert(
                workoutId: w,
                exerciseId: 'bench',
                exerciseOrder: 0,
                setIndex: i,
                setType: SetType.weightReps,
                weightKg: const Value(60),
                reps: const Value(8),
                completedAt: start.add(Duration(minutes: i)),
              ),
            );
      }
    });
    await pump(t, db);
    expect(find.byKey(const Key('today-card')), findsOneWidget);
    expect(
      find.text('Chest still needs rest from your last workout.'),
      findsOneWidget,
    );
    await done(t, db);
  });
}
