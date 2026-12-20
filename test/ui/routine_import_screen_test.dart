import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/routine_import.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/settings/routine_import_screen.dart';

void main() {
  Future<AppDatabase> setUpDb(
    WidgetTester tester, {
    List<String> routines = const [],
  }) async {
    final db = AppDatabase.forTesting();
    await tester.runAsync(() async {
      await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: 'pullups',
              name: 'Pullups',
              category: 'strength',
              primaryMuscles: const ['lats'],
              secondaryMuscles: const [],
              instructions: const [],
              images: const [],
              setType: SetType.bodyweightReps,
              isCustom: false,
            ),
          );
      for (final name in routines) {
        final id = await RoutineRepo(db).create(name);
        await RoutineRepo(db).addExercise(id, 'pullups');
      }
    });
    return db;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> open(
    WidgetTester tester,
    AppDatabase db,
    String text,
    List<ImportOutcome?> results,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (exercises, routines) = (await tester.runAsync(
      () async => (
        await db.select(db.exercises).get(),
        await RoutineRepo(db).watchAll().first,
      ),
    ))!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => results.add(
                await Navigator.of(context).push<ImportOutcome>(
                  MaterialPageRoute(
                    builder: (_) => RoutineImportScreen(
                      file: parseRoutineImport(text),
                      exercises: exercises,
                      routines: routines,
                    ),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  }

  Future<List<String>> routineNames(
    WidgetTester tester,
    AppDatabase db,
  ) async => (await tester.runAsync(
    () async => [for (final r in await db.select(db.routines).get()) r.name],
  ))!;

  testWidgets('preview lists routines and new exercises, then imports', (
    tester,
  ) async {
    final db = await setUpDb(tester);
    final results = <ImportOutcome?>[];
    await open(tester, db, '''
routines:
  - {name: Warm, lines: [{exercise: Wrist Circles, seconds_per_set: 30}]}
  - name: Main
    lines:
      - {linked_routine: Warm}
      - {exercise: pull-ups, sets: 4, reps: 8, rest_seconds: 150}
''', results);

    expect(find.text('Warm'), findsOneWidget);
    expect(find.text('Main'), findsOneWidget);
    expect(find.text('1 exercise · 1× per week'), findsNWidgets(2));
    expect(find.text('New exercises (1)'), findsOneWidget);
    expect(find.text('timed · strength · details guessed'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);

    await tester.tap(find.text('Main'));
    await settle(tester);
    expect(find.text('Pullups'), findsOneWidget);
    expect(find.text('4 × 8 · rest 2:30'), findsOneWidget);

    await tester.tap(find.text('Import 2 routines'));
    await settle(tester);
    expect(results.single!.message, 'Imported 2 routines');
    expect(await routineNames(tester, db), ['Warm', 'Main']);
    await close(tester, db);
  });

  testWidgets('a same-named routine replaces yours unless switched off', (
    tester,
  ) async {
    final db = await setUpDb(tester, routines: ['Push', 'Legs']);
    const text = '''
routines:
  - {name: Push, lines: [{exercise: Pullups, sets: 5, reps: 3}]}
  - {name: Legs, lines: [{exercise: Pullups, sets: 2, reps: 2}]}
''';
    final results = <ImportOutcome?>[];
    await open(tester, db, text, results);

    expect(find.text('Replace your "Push"'), findsOneWidget);
    expect(find.text('Replace your "Legs"'), findsOneWidget);
    expect(
      find.text('Replaces yours · 1 exercise · 1× per week'),
      findsNWidgets(2),
    );

    // Keep both for Legs.
    await tester.tap(find.text('Replace your "Legs"'));
    await settle(tester);
    expect(find.text('Off: imported beside it as "Legs (2)"'), findsOneWidget);
    expect(find.text('Legs (2)'), findsOneWidget);

    await tester.tap(find.text('Import 2 routines'));
    await settle(tester);
    expect(results.single!.message, 'Imported 1 routine, replaced 1 routine');
    expect(await routineNames(tester, db), ['Push', 'Legs', 'Legs (2)']);
    final push = await tester.runAsync(
      () async => (await RoutineRepo(db).get(1)).items.single.$1.targetSets,
    );
    expect(push, 5);
    await close(tester, db);
  });

  testWidgets('errors block the import', (tester) async {
    final db = await setUpDb(tester);
    await open(tester, db, '''
routines:
  - {name: Main, lines: [{linked_routine: Missing}]}
''', []);
    expect(
      find.text('"Main" links "Missing", which is not in the file or the app.'),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(find.text('Fix the errors in Claude first'), findsOneWidget);
    await close(tester, db);
  });
}
