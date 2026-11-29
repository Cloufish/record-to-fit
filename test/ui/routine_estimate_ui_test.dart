import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/routines/routine_editor_screen.dart';
import 'package:record_to_fit/ui/routines/routines_screen.dart';
import 'package:record_to_fit/ui/settings/settings_screen.dart';
import 'package:record_to_fit/ui/workout/day_sheet.dart';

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

Future<void> _exercise(AppDatabase db) => db
    .into(db.exercises)
    .insert(
      ExercisesCompanion.insert(
        id: 'a',
        name: 'Bench',
        category: 'strength',
        primaryMuscles: const ['chest'],
        secondaryMuscles: const [],
        instructions: const [],
        images: const [],
        setType: SetType.weightReps,
        isCustom: false,
      ),
    );

void main() {
  // One default item is 3 sets, rest 90 s: 3*30 + 2*90 = 270 s -> 5 min.
  testWidgets('editor header shows the estimate and updates live', (t) async {
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final db = AppDatabase.forTesting();
    late int id;
    late int itemId;
    await t.runAsync(() async {
      await _exercise(db);
      final repo = RoutineRepo(db);
      id = await repo.create('Push');
      itemId = await repo.addExercise(id, 'a');
    });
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
    expect(find.text('≈ 5 min · 1 exercise · 3 sets'), findsOneWidget);

    await t.runAsync(
      () => RoutineRepo(db).updateItem(
        RoutineExercisesCompanion(
          id: Value(itemId),
          targetSets: const Value(4),
        ),
      ),
    );
    await _settle(t);
    // 4*30 + 3*90 = 390 s -> 6.5 -> 7 min.
    expect(find.text('≈ 7 min · 1 exercise · 4 sets'), findsOneWidget);

    await t.runAsync(() => SettingsRepo(db).setSetSeconds(60));
    await _settle(t);
    // 4*60 + 3*90 = 510 s -> 8.5 -> 9 min.
    expect(find.text('≈ 9 min · 1 exercise · 4 sets'), findsOneWidget);
    await _close(t, db);
  });

  testWidgets('empty routine shows no estimate', (t) async {
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final db = AppDatabase.forTesting();
    late int id;
    await t.runAsync(() async => id = await RoutineRepo(db).create('Empty'));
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
    expect(find.textContaining('≈'), findsNothing);
    await _close(t, db);
  });

  testWidgets('routines list shows the estimate', (t) async {
    final db = AppDatabase.forTesting();
    await t.runAsync(() async {
      await _exercise(db);
      final repo = RoutineRepo(db);
      final id = await repo.create('Push');
      await repo.addExercise(id, 'a');
      await repo.create('Empty');
    });
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        ],
        child: const MaterialApp(home: RoutinesScreen()),
      ),
    );
    await _settle(t);
    expect(find.text('1 exercise · 1x per week · ≈ 5 min'), findsOneWidget);
    expect(find.text('0 exercises · 1x per week'), findsOneWidget);
    await _close(t, db);
  });

  testWidgets('day sheet planned line includes the estimate', (t) async {
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final db = AppDatabase.forTesting();
    late int id;
    await t.runAsync(() async {
      await _exercise(db);
      final repo = RoutineRepo(db);
      id = await repo.create('Push Day');
      await repo.addExercise(id, 'a');
    });
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: Scaffold(
            body: DaySheet(
              day: DayPlan(
                date: DateTime(2026, 11, 6),
                planned: true,
                routineId: id,
              ),
              today: DateTime(2026, 11, 4),
              routineName: 'Push Day',
            ),
          ),
        ),
      ),
    );
    await _settle(t);
    expect(find.text('Planned: Push Day · ≈ 5 min'), findsOneWidget);
    await _close(t, db);
  });

  testWidgets('settings: time per set is validated 5-300 and saved', (t) async {
    final db = AppDatabase.forTesting();
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await _settle(t);
    final repo = ProviderScope.containerOf(
      t.element(find.byType(SettingsScreen)),
    ).read(settingsRepoProvider);
    await t.scrollUntilVisible(
      find.byKey(const Key('set-seconds')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.byKey(const Key('set-seconds')));
    await t.pump();
    expect(find.text('30 s'), findsOneWidget);
    await t.tap(find.byKey(const Key('set-seconds')));
    await t.pumpAndSettle();
    for (final bad in ['4', '301', '']) {
      await t.enterText(find.byKey(const Key('set-seconds-field')), bad);
      await t.tap(find.text('Save'));
      await t.pump();
      expect(find.text('Enter 5-300'), findsOneWidget);
    }
    await t.enterText(find.byKey(const Key('set-seconds-field')), '45');
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(await t.runAsync(repo.setSeconds), 45);
    expect(find.text('45 s'), findsOneWidget);
    await _close(t, db);
  });
}
