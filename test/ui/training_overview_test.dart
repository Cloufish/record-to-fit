import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/progress/training_overview.dart';

void main() {
  // A Thursday; the week started Monday 21 December.
  final now = DateTime(2026, 12, 24, 12);

  Future<void> workout(
    AppDatabase db,
    DateTime start,
    int sets,
    double kg,
  ) async {
    final w = await db
        .into(db.workouts)
        .insert(
          WorkoutsCompanion.insert(
            startedAt: start,
            finishedAt: Value(start.add(const Duration(hours: 1))),
          ),
        );
    for (var i = 0; i < sets; i++) {
      await db
          .into(db.workoutSets)
          .insert(
            WorkoutSetsCompanion.insert(
              workoutId: w,
              exerciseId: 'bench',
              exerciseOrder: 0,
              setIndex: i,
              setType: SetType.weightReps,
              weightKg: Value(kg),
              reps: const Value(8),
              completedAt: start.add(Duration(minutes: i * 3)),
            ),
          );
    }
  }

  Future<AppDatabase> seed(WidgetTester t) async {
    final db = AppDatabase.forTesting();
    await t.runAsync(
      () => db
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
          ),
    );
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
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(children: [ThisWeekCard(), RecentRecords()]),
            ),
          ),
        ),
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

  Finder inside(String key, String text) =>
      find.descendant(of: find.byKey(Key(key)), matching: find.text(text));

  test('record day labels', () {
    expect(recordDayLabel(DateTime(2026, 12, 24, 8), now), 'Today');
    expect(recordDayLabel(DateTime(2026, 12, 23, 22), now), 'Yesterday');
    expect(recordDayLabel(DateTime(2026, 12, 8, 18), now), '8 Dec');
  });

  testWidgets('this week against last week, and records still standing', (
    t,
  ) async {
    final db = await seed(t);
    await t.runAsync(() async {
      await workout(db, DateTime(2026, 12, 10, 18), 2, 40);
      await workout(db, DateTime(2026, 12, 15, 18), 2, 50);
      await workout(db, DateTime(2026, 12, 22, 18), 3, 60);
    });
    await pump(t, db);

    expect(inside('this-week-workouts', '1'), findsOneWidget);
    expect(inside('this-week-workouts', 'workout'), findsOneWidget);
    expect(inside('this-week-workouts', 'last week 1'), findsOneWidget);
    expect(inside('this-week-sets', '3'), findsOneWidget);
    expect(inside('this-week-sets', 'last week 2'), findsOneWidget);
    expect(inside('this-week-volume', '1 440'), findsOneWidget);
    expect(inside('this-week-volume', 'last week 800'), findsOneWidget);

    // Dec 22 beat Dec 15, and Dec 10 had nothing earlier to beat.
    expect(inside('recent-records', 'Bench Press'), findsOneWidget);
    expect(inside('recent-records', '22 Dec'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('recent-records')),
        matching: find.textContaining('Heaviest weight'),
      ),
      findsOneWidget,
    );
    await done(t, db);
  });

  testWidgets('nothing logged: zeros and an empty records note', (t) async {
    final db = await seed(t);
    await pump(t, db);
    expect(inside('this-week-workouts', '0'), findsOneWidget);
    expect(inside('this-week-workouts', 'last week 0'), findsOneWidget);
    expect(find.byKey(const Key('recent-records-empty')), findsOneWidget);
    await done(t, db);
  });
}
