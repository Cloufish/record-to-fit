import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/workout/calendar_section.dart';

void main() {
  testWidgets('shows trained, missed and today-planned marks and the streak', (
    tester,
  ) async {
    final db = AppDatabase.forTesting();
    // Wednesday 2026-11-04; plan Mon/Tue/Wed since Nov 1, trained Tuesday only.
    final today = DateTime(2026, 11, 4, 10);
    await tester.runAsync(() async {
      await PlanRepo(db, () => DateTime(2026, 11, 1, 9)).setWeeklyPattern({
        for (var w = 1; w <= 7; w++) w: PatternDay(planned: w <= 3),
      });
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
      final w = await db
          .into(db.workouts)
          .insert(
            WorkoutsCompanion.insert(startedAt: DateTime(2026, 11, 3, 18)),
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
              weightKg: const Value(50),
              reps: const Value(5),
              completedAt: DateTime(2026, 11, 3, 18),
            ),
          );
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          workoutClockProvider.overrideWithValue(() => today),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: CalendarSection())),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }

    expect(find.text('✓'), findsOneWidget);
    expect(find.text('✗'), findsOneWidget);
    expect(find.text('●'), findsOneWidget);
    expect(find.text('🔥 Streak: 1 planned workout in a row'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });
}
