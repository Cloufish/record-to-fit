import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/library/exercise_detail_screen.dart';

void main() {
  late AppDatabase db;
  late RoutineRepo repo;
  late int push;

  Future<void> insertExercise(
    String id,
    String name, {
    bool archived = false,
  }) async {
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: id,
            name: name,
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: archived,
          ),
        );
    if (archived) {
      await (db.update(db.exercises)..where((e) => e.id.equals(id))).write(
        const ExercisesCompanion(archived: Value(true)),
      );
    }
  }

  Future<void> open(WidgetTester tester, String id) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        ],
        child: MaterialApp(home: ExerciseDetailScreen(exerciseId: id)),
      ),
    );
    await settle(tester);
  }

  Future<void> teardown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  }

  Future<void> setup(WidgetTester tester, {bool archived = false}) async {
    db = AppDatabase.forTesting();
    repo = RoutineRepo(db);
    await tester.runAsync(() async {
      await insertExercise('a', 'Bench');
      if (archived) await insertExercise('z', 'Old', archived: true);
      push = await repo.create('Push Day');
      await repo.create('Legs');
    });
  }

  testWidgets('adds exercise to chosen routine', (tester) async {
    await setup(tester);
    await open(tester, 'a');
    await tester.tap(find.text('Add to routine').first);
    await settle(tester);
    await tester.tap(find.text('Push Day'));
    await settle(tester);
    final items = (await tester.runAsync(() => repo.get(push)))!.items;
    expect(items, hasLength(1));
    final i = items.single.$1;
    expect((i.targetSets, i.targetReps, i.restSeconds), (3, 10, 90));
    expect(find.text('Added to Push Day'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('asks before adding a duplicate', (tester) async {
    await setup(tester);
    await tester.runAsync(() => repo.addExercise(push, 'a'));
    await open(tester, 'a');
    await tester.tap(find.text('Add to routine').first);
    await settle(tester);
    await tester.tap(find.text('Push Day'));
    await settle(tester);
    expect(
      find.text('Bench is already in Push Day. Add again?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect((await tester.runAsync(() => repo.get(push)))!.items, hasLength(1));

    await tester.tap(find.text('Add to routine').first);
    await settle(tester);
    await tester.tap(find.text('Push Day'));
    await settle(tester);
    await tester.tap(find.text('Add again'));
    await settle(tester);
    expect((await tester.runAsync(() => repo.get(push)))!.items, hasLength(2));
    await teardown(tester);
  });

  testWidgets('new routine from sheet', (tester) async {
    await setup(tester);
    await open(tester, 'a');
    await tester.tap(find.text('Add to routine').first);
    await settle(tester);
    await tester.tap(find.text('+ New routine'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Pull');
    await tester.tap(find.text('Create'));
    await settle(tester);
    final all = (await tester.runAsync(() => repo.watchAll().first))!;
    final pull = all.singleWhere((r) => r.routine.name == 'Pull');
    expect(pull.items.single.$2.id, 'a');
    await teardown(tester);
  });

  testWidgets('hidden for archived exercise', (tester) async {
    await setup(tester, archived: true);
    await open(tester, 'z');
    expect(find.text('Old'), findsWidgets);
    expect(find.text('Add to routine'), findsNothing);
    expect(find.byTooltip('Add to routine'), findsNothing);
    await teardown(tester);
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}
