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
  testWidgets('select two lines and set their rest in one go', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting();
    late int routineId;
    await tester.runAsync(() async {
      for (final (id, name, type) in [
        ('a', 'Bench', SetType.weightReps),
        ('p', 'Plank', SetType.timed),
        ('c', 'Curl', SetType.weightReps),
      ]) {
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
                setType: type,
                isCustom: false,
              ),
            );
      }
      final repo = RoutineRepo(db);
      routineId = await repo.create('Push');
      await repo.addExercise(routineId, 'a');
      await repo.addExercise(routineId, 'p');
      await repo.addExercise(routineId, 'c');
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
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(seconds: 1));
    }

    await settle();
    final before = await tester.runAsync(
      () async =>
          (await RoutineRepo(db).get(routineId)).items
              .map((e) => e.$1)
              .toList(),
    );

    await tester.longPress(find.text('Bench'));
    await settle();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(find.text('Plank'));
    await settle();
    expect(find.text('2 selected'), findsOneWidget);
    // Remove buttons are hidden while selecting.
    expect(find.byTooltip('Remove Bench'), findsNothing);

    await tester.tap(find.byTooltip('Edit selected'));
    await settle();
    expect(find.text('Edit 2 exercises'), findsOneWidget);
    // Duration and weight each apply to one of the two lines.
    expect(find.text('Applies to 1 of 2'), findsNWidgets(3));

    await tester.enterText(
      find.widgetWithText(TextField, 'Rest (seconds)'),
      '120',
    );
    await tester.tap(find.text('Save'));
    await settle();

    expect(find.text('2 selected'), findsNothing);
    expect(find.text('Edit routine'), findsOneWidget);

    final after = await tester.runAsync(
      () async =>
          (await RoutineRepo(db).get(routineId)).items
              .map((e) => e.$1)
              .toList(),
    );
    expect(
      [for (final i in after!) i.restSeconds],
      [120, 120, before![2].restSeconds],
    );
    for (var i = 0; i < 3; i++) {
      expect(after[i].targetSets, before[i].targetSets);
      expect(after[i].targetReps, before[i].targetReps);
      expect(after[i].targetSeconds, before[i].targetSeconds);
    }

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });
}
