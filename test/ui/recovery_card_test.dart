import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/workout/recovery_card.dart';

void main() {
  final now = DateTime(2026, 12, 24, 12);

  Future<AppDatabase> seed(WidgetTester t, int chestSets) async {
    final db = AppDatabase.forTesting();
    await t.runAsync(() async {
      await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: 'bench',
              name: 'Bench Press',
              category: 'strength',
              primaryMuscles: const ['chest'],
              secondaryMuscles: const ['triceps'],
              instructions: const [],
              images: const [],
              setType: SetType.weightReps,
              isCustom: false,
            ),
          );
      final start = now.subtract(const Duration(hours: 2));
      final w = await db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(
              startedAt: start,
              finishedAt: Value(start.add(const Duration(hours: 1))),
            ),
          );
      for (var i = 0; i < chestSets; i++) {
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
                completedAt: start.add(Duration(minutes: i * 3)),
              ),
            );
      }
    });
    return db;
  }

  Future<void> pump(WidgetTester t, AppDatabase db) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
          workoutClockProvider.overrideWithValue(() => now),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: RecoveryCard())),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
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

  testWidgets('a hard chest day: chest needs rest, triceps recover', (t) async {
    final db = await seed(t, 5);
    await pump(t, db);
    expect(find.byKey(const Key('recovery-card')), findsOneWidget);
    expect(find.text('Needs rest'), findsOneWidget);
    expect(find.text('Recovering'), findsOneWidget);
    expect(find.textContaining('Chest'), findsOneWidget);
    expect(find.textContaining('Triceps'), findsOneWidget);
    expect(find.textContaining('fresh in'), findsNWidgets(2));
    await done(t, db);
  });

  testWidgets('no recent training: everything is fresh', (t) async {
    final db = await seed(t, 0);
    await pump(t, db);
    expect(find.byKey(const Key('recovery-all-fresh')), findsOneWidget);
    await done(t, db);
  });

  test('fresh-in text', () {
    expect(freshInText(now.add(const Duration(minutes: 20)), now), 'in 1 h');
    expect(freshInText(now.add(const Duration(hours: 20)), now), 'in 20 h');
    expect(freshInText(now.add(const Duration(hours: 30)), now), 'in 1 day');
    expect(freshInText(now.add(const Duration(hours: 50)), now), 'in 2 days');
  });
}
