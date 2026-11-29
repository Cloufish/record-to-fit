import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/popularity.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/library/library_screen.dart';

void main() {
  late AppDatabase db;

  Future<void> insertExercise(String id, String name) => db
      .into(db.exercises)
      .insert(
        ExercisesCompanion.insert(
          id: id,
          name: name,
          category: 'strength',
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

  Future<void> teardown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  }

  testWidgets('shows stars and usage, sorts by usage, A-Z persists', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    db = AppDatabase.forTesting();
    final now = DateTime.now();
    await tester.runAsync(() async {
      await insertExercise('a', 'Alpha');
      await insertExercise('z', 'Zulu');
      for (var d = 1; d <= 2; d++) {
        final w = await db
            .into(db.workouts)
            .insert(
              WorkoutsCompanion.insert(
                startedAt: now.subtract(Duration(days: d)),
                finishedAt: Value(now.subtract(Duration(days: d))),
              ),
            );
        await db
            .into(db.workoutSets)
            .insert(
              WorkoutSetsCompanion.insert(
                workoutId: w,
                exerciseId: 'z',
                exerciseOrder: 0,
                setIndex: 0,
                setType: SetType.weightReps,
                completedAt: now,
              ),
            );
      }
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
          curatedPopularityProvider.overrideWith((ref) async => {'a': 5}),
        ],
        child: const MaterialApp(home: LibraryScreen()),
      ),
    );
    await settle(tester);

    await tester.tap(find.byTooltip('List view'));
    await settle(tester);

    expect(find.text('Used 2×'), findsOneWidget);
    expect(find.text('Used 0×'), findsNothing);
    expect(find.byIcon(Icons.star), findsWidgets);
    // Used exercise first although Alpha has 5 stars.
    expect(
      tester.getTopLeft(find.text('Zulu')).dy <
          tester.getTopLeft(find.text('Alpha')).dy,
      isTrue,
    );

    await tester.tap(find.byTooltip('Sort'));
    await settle(tester);
    await tester.tap(find.text('A–Z').last);
    await settle(tester);
    expect(
      tester.getTopLeft(find.text('Alpha')).dy <
          tester.getTopLeft(find.text('Zulu')).dy,
      isTrue,
    );
    final saved = await tester.runAsync(SettingsRepo(db).librarySort);
    expect(saved, LibrarySort.alphabetical);
    await teardown(tester);
  });
}
