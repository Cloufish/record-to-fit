import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/routine_phase.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/library/library_screen.dart';

void main() {
  late AppDatabase db;

  Future<void> insertExercise(String id, String name, String category) => db
      .into(db.exercises)
      .insert(
        ExercisesCompanion.insert(
          id: id,
          name: name,
          category: category,
          equipment: const Value('other'),
          primaryMuscles: const ['chest'],
          secondaryMuscles: const [],
          instructions: const [],
          images: const [],
          setType: SetType.weightReps,
          isCustom: false,
        ),
      );

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('rows show category and phase; chips filter', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    db = AppDatabase.forTesting();
    await tester.runAsync(() async {
      await insertExercise('bench', 'Bench', 'strength');
      await insertExercise('ham', 'Hamstring Stretch', 'stretching');
      await insertExercise('run', 'Treadmill', 'cardio');
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
          curatedPopularityProvider.overrideWith((ref) async => {}),
          routinePhaseTagsProvider.overrideWith(
            (ref) async => {
              'ham': {RoutinePhase.cooldown},
              'run': {RoutinePhase.warmup},
            },
          ),
        ],
        child: const MaterialApp(home: LibraryScreen()),
      ),
    );
    await settle(tester);

    await tester.tap(find.byTooltip('List view'));
    await settle(tester);

    expect(find.textContaining('Stretching · Cool-down'), findsOneWidget);
    expect(find.textContaining('Cardio · Warm-up'), findsOneWidget);
    expect(find.text('Bench'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Cool-down'));
    await settle(tester);
    expect(find.text('Hamstring Stretch'), findsOneWidget);
    expect(find.text('Bench'), findsNothing);
    expect(find.text('Treadmill'), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, 'Warm-up'));
    await settle(tester);
    expect(find.text('Treadmill'), findsOneWidget);
    expect(find.text('Hamstring Stretch'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });
}
