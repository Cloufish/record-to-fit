import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/routines/routine_editor_screen.dart';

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

Future<void> _exercise(AppDatabase db, String id) => db
    .into(db.exercises)
    .insert(
      ExercisesCompanion.insert(
        id: id,
        name: 'Ex $id',
        category: 'strength',
        primaryMuscles: const ['chest'],
        secondaryMuscles: const [],
        instructions: const [],
        images: const [],
        setType: SetType.weightReps,
        isCustom: false,
      ),
    );

Future<void> _show(WidgetTester t, AppDatabase db, int id) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appDocsDirProvider.overrideWithValue(Directory.systemTemp),
      ],
      child: MaterialApp(home: RoutineEditorScreen(routineId: id)),
    ),
  );
  await _settle(t);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  testWidgets('the header counts the exercises and sets of its blocks', (
    t,
  ) async {
    final db = AppDatabase.forTesting();
    late int push;
    await t.runAsync(() async {
      await _exercise(db, 'a');
      await _exercise(db, 'b');
      final repo = RoutineRepo(db);
      push = await repo.create('Push');
      final warm = await repo.create('Warm-up');
      await repo.addExercise(warm, 'a');
      await repo.addExercise(push, 'b');
      await repo.addBlock(push, warm);
    });
    await _show(t, db, push);
    expect(find.textContaining('2 exercises · 6 sets'), findsOneWidget);
    await _close(t, db);
  });

  testWidgets('a block row reads name, exercise count and estimate', (t) async {
    final db = AppDatabase.forTesting();
    late int push;
    await t.runAsync(() async {
      await _exercise(db, 'a');
      await _exercise(db, 'b');
      final repo = RoutineRepo(db);
      push = await repo.create('Push');
      final warm = await repo.create('Warm-up');
      await repo.addExercise(warm, 'a');
      await repo.addExercise(push, 'b');
      await repo.addBlock(push, warm);
    });
    await _show(t, db, push);
    // One default line: 3*30 + 2*90 = 270 s -> 5 min.
    expect(find.text('🔗 Warm-up · 1 exercise · ≈ 5 min'), findsOneWidget);
    expect(find.byTooltip('Remove Warm-up'), findsOneWidget);
    expect(find.text('Used inside Push'), findsNothing);

    await t.tap(find.byTooltip('Remove Warm-up'));
    await _settle(t);
    expect(find.textContaining('🔗'), findsNothing);
    await _close(t, db);
  });

  testWidgets('the block picker lists only eligible routines', (t) async {
    final db = AppDatabase.forTesting();
    late int push;
    await t.runAsync(() async {
      final repo = RoutineRepo(db);
      push = await repo.create('Push');
      final warm = await repo.create('Warm-up');
      final cool = await repo.create('Cool-down');
      final legs = await repo.create('Legs');
      await repo.addBlock(legs, cool); // Legs has blocks: not eligible.
      await repo.addBlock(push, warm); // already linked: not eligible.
    });
    await _show(t, db, push);
    await t.tap(find.text('Add routine block'));
    await t.pumpAndSettle();
    await _settle(t);
    expect(find.widgetWithText(ListTile, 'Cool-down'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Warm-up'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Legs'), findsNothing);
    expect(find.widgetWithText(ListTile, 'Push'), findsNothing);

    await t.tap(find.widgetWithText(ListTile, 'Cool-down'));
    await t.pumpAndSettle();
    await _settle(t);
    expect(find.text('🔗 Cool-down · 0 exercises'), findsOneWidget);
    await _close(t, db);
  });

  testWidgets('a routine used as a block hides Routine block with a note', (
    t,
  ) async {
    final db = AppDatabase.forTesting();
    late int warm;
    await t.runAsync(() async {
      final repo = RoutineRepo(db);
      final push = await repo.create('Push');
      final pull = await repo.create('Pull');
      warm = await repo.create('Warm-up');
      await repo.addBlock(push, warm);
      await repo.addBlock(pull, warm);
    });
    await _show(t, db, warm);
    expect(find.text('Add routine block'), findsNothing);
    expect(find.text('Used inside Push, Pull'), findsOneWidget);
    expect(find.text('Add exercise'), findsOneWidget);
    await _close(t, db);
  });

  testWidgets('deleting a linked routine confirms, parents keep other lines', (
    t,
  ) async {
    final db = AppDatabase.forTesting();
    late int warm;
    late int push;
    late int pull;
    await t.runAsync(() async {
      await _exercise(db, 'a');
      await _exercise(db, 'b');
      final repo = RoutineRepo(db);
      push = await repo.create('Push');
      pull = await repo.create('Pull');
      warm = await repo.create('Warm-up');
      await repo.addExercise(push, 'a');
      await repo.addExercise(pull, 'b');
      await repo.addBlock(push, warm);
      await repo.addBlock(pull, warm);
    });
    await _show(t, db, warm);
    await t.tap(find.byTooltip('Delete routine'));
    await _settle(t);
    expect(
      find.text(
        'Warm-up is used in Push and Pull. '
        'Delete it and remove it from those routines?',
      ),
      findsOneWidget,
    );
    await t.tap(find.text('Delete'));
    await _settle(t);
    final repo = RoutineRepo(db);
    final p = await t.runAsync(() => repo.get(push));
    final q = await t.runAsync(() => repo.get(pull));
    expect(p!.blocks, isEmpty);
    expect(p.items.single.$2.id, 'a');
    expect(q!.blocks, isEmpty);
    expect(q.items.single.$2.id, 'b');
    await _close(t, db);
  });

  testWidgets('an unlinked routine keeps the plain delete text', (t) async {
    final db = AppDatabase.forTesting();
    late int id;
    await t.runAsync(() async => id = await RoutineRepo(db).create('Solo'));
    await _show(t, db, id);
    await t.tap(find.byTooltip('Delete routine'));
    await _settle(t);
    expect(find.text('Past workouts are kept.'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await _settle(t);
    await _close(t, db);
  });
}
