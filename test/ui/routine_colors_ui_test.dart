import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/routine_colors.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/routines/routine_editor_screen.dart';
import 'package:record_to_fit/ui/routines/routines_screen.dart';
import 'package:record_to_fit/ui/workout/calendar_section.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump();
  }
}

Future<void> _close(WidgetTester t, AppDatabase db) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 1));
  await t.runAsync(db.close);
}

Future<void> _addExercise(AppDatabase db) => db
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

Future<void> _train(AppDatabase db, DateTime at, int? routineId) async {
  final w = await db
      .into(db.workouts)
      .insert(
        WorkoutsCompanion.insert(startedAt: at, routineId: Value(routineId)),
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
          completedAt: at,
        ),
      );
}

/// Fill of the dot widget keyed [key].
Color? dotColor(WidgetTester t, String key) =>
    (t
                .widget<Container>(
                  find.descendant(
                    of: find.byKey(Key(key)),
                    matching: find.byType(Container),
                  ),
                )
                .decoration!
            as BoxDecoration)
        .color;

BoxDecoration _deco(WidgetTester t, String key) =>
    t.widget<Container>(find.byKey(Key(key))).decoration! as BoxDecoration;

void main() {
  testWidgets(
    'calendar marks use routine colours; legend lists month routines',
    (tester) async {
      final db = AppDatabase.forTesting();
      // Wednesday 2026-11-11. Plan Mon Push, Tue Pull, Wed Push.
      final today = DateTime(2026, 11, 11, 10);
      await tester.runAsync(() async {
        await _addExercise(db);
        final routines = RoutineRepo(db);
        final push = await routines.create('Push');
        final pull = await routines.create('Pull');
        await routines.create('Legs');
        await PlanRepo(db, () => DateTime(2026, 11, 1, 9)).setWeeklyPattern({
          1: PatternDay(planned: true, routineId: push),
          2: PatternDay(planned: true, routineId: pull),
          3: PatternDay(planned: true, routineId: push),
          for (var w = 4; w <= 7; w++) w: const PatternDay(planned: false),
        });
        await _train(db, DateTime(2026, 11, 2, 18), push); // Mon: trained
        await _train(db, DateTime(2026, 11, 7, 18), null); // Sat: empty workout
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            workoutClockProvider.overrideWithValue(() => today),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: CalendarSection()),
            ),
          ),
        ),
      );
      await _settle(tester);

      // Trained: filled routine colour with a white tick.
      expect(_deco(tester, 'mark-2').color, routineColors[0]);
      final tick = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('mark-2')),
          matching: find.text('✓'),
        ),
      );
      expect(tick.style?.color, Colors.white);
      // Missed: routine-coloured outline, red cross.
      final missed = _deco(tester, 'mark-3');
      expect(missed.color, isNull);
      expect((missed.border! as Border).top.color, routineColors[1]);
      final cross = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('mark-3')),
          matching: find.text('✗'),
        ),
      );
      expect(cross.style?.color, ThemeData().colorScheme.error);
      // Empty workout: green success fill, never grey.
      expect(_deco(tester, 'mark-7').color, trainedFallbackColor);
      // Today planned: outline in the routine colour plus a dot.
      final todayMark = _deco(tester, 'mark-11');
      expect(todayMark.color, isNull);
      expect((todayMark.border! as Border).top.color, routineColors[0]);
      expect(
        find.descendant(
          of: find.byKey(const Key('mark-11')),
          matching: find.text('●'),
        ),
        findsOneWidget,
      );

      // Legend: routines present in the month only.
      final legend = find.byKey(const Key('calendar-legend'));
      expect(
        find.descendant(of: legend, matching: find.text('Push')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: legend, matching: find.text('Pull')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: legend, matching: find.text('Legs')),
        findsNothing,
      );

      await _close(tester, db);
    },
  );

  testWidgets('trained day of a pre-colour routine shows its auto colour', (
    tester,
  ) async {
    final db = AppDatabase.forTesting();
    final today = DateTime(2026, 11, 11, 10);
    await tester.runAsync(() async {
      await _addExercise(db);
      final id = await db
          .into(db.routines)
          .insert(RoutinesCompanion.insert(name: 'Old', sortOrder: 0));
      await _train(db, DateTime(2026, 11, 2, 18), id);
      await RoutineRepo(db).ensureRoutineColors(); // what main() does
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
    await _settle(tester);
    expect(_deco(tester, 'mark-2').color, routineColors[0]);
    await _close(tester, db);
  });

  testWidgets('editor swatch change persists; routines list shows the dot', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting();
    late int id;
    await tester.runAsync(() async {
      id = await RoutineRepo(db).create('Push');
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        ],
        child: MaterialApp(home: RoutineEditorScreen(routineId: id)),
      ),
    );
    await _settle(tester);

    await tester.tap(find.byKey(const Key('swatch-3')));
    await _settle(tester);
    final stored = await tester.runAsync(
      () => SettingsRepo(db).routineColorIndex(id),
    );
    expect(stored, 3);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        ],
        child: const MaterialApp(home: RoutinesScreen()),
      ),
    );
    await _settle(tester);
    expect(dotColor(tester, 'routine-dot-$id'), routineColors[3]);

    await _close(tester, db);
  });
}
