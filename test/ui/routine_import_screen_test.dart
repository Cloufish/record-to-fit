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
  Future<(AppDatabase, ImportPreview)> setUpDb(
    WidgetTester tester,
    String text,
  ) async {
    final db = AppDatabase.forTesting();
    late ImportPreview p;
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
      p = resolveImport(
        parseRoutineImport(text),
        exercises: await db.select(db.exercises).get(),
        routines: await RoutineRepo(db).watchAll().first,
      );
    });
    return (db, p);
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

  Widget app(AppDatabase db, ImportPreview p, List<int?> results) =>
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => results.add(
                await Navigator.of(context).push<int>(
                  MaterialPageRoute(
                    builder: (_) => RoutineImportScreen(preview: p),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );

  testWidgets('preview lists routines and new exercises, then imports', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (db, p) = await setUpDb(tester, '''
routines:
  - {name: Warm, lines: [{exercise: Wrist Circles, seconds_per_set: 30}]}
  - name: Main
    lines:
      - {linked_routine: Warm}
      - {exercise: pull-ups, sets: 4, reps: 8, rest_seconds: 150}
''');
    final results = <int?>[];
    await tester.pumpWidget(app(db, p, results));
    await tester.tap(find.text('open'));
    await settle(tester);

    expect(find.text('Warm'), findsOneWidget);
    expect(find.text('Main'), findsOneWidget);
    expect(find.text('1 exercise · 1× per week'), findsNWidgets(2));
    expect(find.text('New exercises (1)'), findsOneWidget);
    expect(find.text('timed · strength · details guessed'), findsOneWidget);

    await tester.tap(find.text('Main'));
    await settle(tester);
    expect(find.text('Pullups'), findsOneWidget);
    expect(find.text('4 × 8 · rest 2:30'), findsOneWidget);

    await tester.tap(find.text('Import 2 routines'));
    await settle(tester);
    expect(results, [2]);
    final names = await tester.runAsync(
      () async => [for (final r in await db.select(db.routines).get()) r.name],
    );
    expect(names, ['Warm', 'Main']);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });

  testWidgets('errors block the import', (tester) async {
    final (db, p) = await setUpDb(tester, '''
routines:
  - {name: Main, lines: [{linked_routine: Missing}]}
''');
    await tester.pumpWidget(app(db, p, []));
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(
      find.text('"Main" links "Missing", which is not in the file or the app.'),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(find.text('Fix the errors in Claude first'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });
}
