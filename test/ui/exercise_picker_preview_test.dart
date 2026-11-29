import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/routines/routine_editor_screen.dart';

void main() {
  late AppDatabase db;
  late RoutineRepo repo;
  late int routineId;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    db = AppDatabase.forTesting();
    repo = RoutineRepo(db);
    await tester.runAsync(() async {
      for (final (id, name) in [('a', 'Bench'), ('b', 'Squat')]) {
        await db
            .into(db.exercises)
            .insert(
              ExercisesCompanion.insert(
                id: id,
                name: name,
                category: 'strength',
                primaryMuscles: const ['chest'],
                secondaryMuscles: const [],
                instructions: ['Do the $name carefully'],
                images: const [],
                setType: SetType.weightReps,
                isCustom: false,
              ),
            );
      }
      routineId = await repo.create('Push Day');
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        ],
        child: MaterialApp(home: RoutineEditorScreen(routineId: routineId)),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Add exercise'));
    await settle(tester);
  }

  Future<int> count(WidgetTester tester) async =>
      (await tester.runAsync(() => repo.get(routineId)))!.items.length;

  Future<void> teardown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  }

  testWidgets('tap opens detail, adds nothing; only one add action', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Bench'));
    await settle(tester);
    expect(find.text('1. Do the Bench carefully'), findsOneWidget);
    expect(await count(tester), 0);
    expect(find.text('Add to routine'), findsOneWidget);
    expect(find.byTooltip('Add to routine'), findsNothing);
    await teardown(tester);
  });

  testWidgets('Add to routine adds and returns to picker with snackbar', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Bench'));
    await settle(tester);
    await tester.tap(find.text('Add to routine'));
    await settle(tester);
    expect(await count(tester), 1);
    expect(find.text('Add exercise'), findsOneWidget); // picker app bar
    expect(find.text('Added Bench'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    // Add a second one, then back out to the editor.
    await tester.tap(find.text('Squat'));
    await settle(tester);
    await tester.tap(find.text('Add to routine'));
    await settle(tester);
    expect(await count(tester), 2);
    await tester.pump(const Duration(seconds: 1));
    await tester.pageBack();
    await settle(tester);
    expect(find.text('Edit routine'), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('duplicate confirm: Cancel adds nothing, Add again adds', (
    tester,
  ) async {
    await open(tester);
    await tester.runAsync(() => repo.addExercise(routineId, 'a'));
    await tester.tap(find.text('Bench'));
    await settle(tester);
    await tester.tap(find.text('Add to routine'));
    await settle(tester);
    expect(
      find.text('Bench is already in Push Day. Add again?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(await count(tester), 1);
    expect(find.text('1. Do the Bench carefully'), findsOneWidget);

    await tester.tap(find.text('Add to routine'));
    await settle(tester);
    await tester.tap(find.text('Add again'));
    await settle(tester);
    expect(await count(tester), 2);
    expect(find.text('Add exercise'), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('double tap adds once and keeps the picker open', (tester) async {
    await open(tester);
    await tester.tap(find.text('Bench'));
    await settle(tester);
    final onPressed = tester
        .widget<FilledButton>(find.byType(FilledButton))
        .onPressed!;
    onPressed();
    onPressed();
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(await count(tester), 1);
    expect(find.text('Add exercise'), findsOneWidget);
    expect(find.text('Added Bench'), findsOneWidget);
    await teardown(tester);
  });
}
