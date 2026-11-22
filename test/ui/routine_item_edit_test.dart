import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/ui/routines/routine_editor_screen.dart';

void main() {
  testWidgets('lb setting: weight field shows lb and unchanged save keeps kg',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting();
    late int routineId;
    late int itemId;
    await tester.runAsync(() async {
      await db.into(db.exercises).insert(ExercisesCompanion.insert(
            id: 'a',
            name: 'Bench',
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ));
      await SettingsRepo(db).setWeightUnit(WeightUnit.lb);
      final repo = RoutineRepo(db);
      routineId = await repo.create('Push');
      itemId = await repo.addExercise(routineId, 'a');
      await repo.updateItem(RoutineExercisesCompanion(
        id: Value(itemId),
        targetWeightKg: const Value(45.359237), // 100 lb
      ));
    });

    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appDocsDirProvider.overrideWithValue(Directory.systemTemp),
      ],
      child: MaterialApp(home: RoutineEditorScreen(routineId: routineId)),
    ));
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
    }

    await settle();
    await tester.tap(find.text('Bench'));
    await settle();

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Target weight (lb, optional)'), findsOneWidget);
    expect(find.widgetWithText(TextField, '100'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await settle();

    final kg = await tester.runAsync(() async =>
        (await RoutineRepo(db).get(routineId)).items.single.$1.targetWeightKg);
    expect(kg, closeTo(45.359237, 1e-9));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });
}
