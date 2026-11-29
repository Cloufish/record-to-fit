import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/library/exercise_detail_screen.dart';
import 'package:record_to_fit/ui/library/library_screen.dart';

void main() {
  late AppDatabase db;

  Future<void> insertExercise(
    String id,
    String name, {
    String category = 'strength',
    String muscle = 'chest',
    List<String> images = const [],
  }) => db
      .into(db.exercises)
      .insert(
        ExercisesCompanion.insert(
          id: id,
          name: name,
          category: category,
          equipment: const Value('other'),
          primaryMuscles: [muscle],
          secondaryMuscles: const [],
          instructions: const [],
          images: images,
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

  Future<void> pumpApp(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
          curatedPopularityProvider.overrideWith((ref) async => {}),
        ],
        child: MaterialApp(home: home),
      ),
    );
    await settle(tester);
  }

  Future<void> seed(WidgetTester tester) async {
    db = AppDatabase.forTesting();
    await tester.runAsync(() async {
      await insertExercise('bench', 'Bench Press');
      await insertExercise('squat', 'Squat', muscle: 'quadriceps');
      await insertExercise('run', 'Treadmill', category: 'cardio');
      await insertExercise('ham', 'Hamstring Stretch', category: 'stretching');
    });
  }

  testWidgets('grid by default, toggle to list persists', (tester) async {
    await seed(tester);
    await pumpApp(tester, const LibraryScreen());

    expect(find.byType(GridView), findsOneWidget);
    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('Chest'), findsWidgets);

    await tester.tap(find.byTooltip('List view'));
    await settle(tester);
    expect(find.byType(GridView), findsNothing);
    expect(find.byType(ListTile), findsWidgets);
    final saved = await tester.runAsync(
      () => SettingsRepo(db).watchLibraryView().first,
    );
    expect(saved, LibraryView.list);

    await tester.tap(find.byTooltip('Grid view'));
    await settle(tester);
    expect(find.byType(GridView), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('icon strip filters by group and category', (tester) async {
    await seed(tester);
    await pumpApp(tester, const LibraryScreen());

    await tester.tap(find.byTooltip('Filter Quads'));
    await settle(tester);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('Bench Press'), findsNothing);
    await tester.tap(find.byTooltip('Filter Quads'));
    await settle(tester);
    expect(find.text('Bench Press'), findsOneWidget);

    await tester.tap(find.byTooltip('Cardio'));
    await settle(tester);
    expect(find.text('Treadmill'), findsOneWidget);
    expect(find.text('Bench Press'), findsNothing);
    await tester.tap(find.byTooltip('Cardio'));
    await settle(tester);
    await tester.tap(find.byTooltip('Stretching'));
    await settle(tester);
    expect(find.text('Hamstring Stretch'), findsOneWidget);
    expect(find.text('Treadmill'), findsNothing);
    await teardown(tester);
  });

  testWidgets('favourites toggle and filter', (tester) async {
    await seed(tester);
    await pumpApp(tester, const LibraryScreen());

    await tester.tap(
      find.descendant(
        of: find.ancestor(of: find.text('Squat'), matching: find.byType(Card)),
        matching: find.byTooltip('Favourite'),
      ),
    );
    await settle(tester);
    final favs = await tester.runAsync(
      () => SettingsRepo(db).watchFavorites().first,
    );
    expect(favs, {'squat'});

    await tester.tap(find.byTooltip('Favourites only'));
    await settle(tester);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('Bench Press'), findsNothing);
    await teardown(tester);
  });

  testWidgets('detail animates two images and pauses', (tester) async {
    db = AppDatabase.forTesting();
    await tester.runAsync(
      () => insertExercise(
        'bench',
        'Bench Press',
        images: ['asset:a.jpg', 'asset:b.jpg'],
      ),
    );
    await pumpApp(tester, const ExerciseDetailScreen(exerciseId: 'bench'));

    expect(find.byKey(const ValueKey('frame-0')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('frame-1')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('frame-0')), findsOneWidget);

    await tester.tap(find.byTooltip('Pause animation'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(const ValueKey('frame-0')), findsOneWidget);
    expect(find.byTooltip('Play animation'), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('single image stays static', (tester) async {
    db = AppDatabase.forTesting();
    await tester.runAsync(
      () => insertExercise('bench', 'Bench Press', images: ['asset:a.jpg']),
    );
    await pumpApp(tester, const ExerciseDetailScreen(exerciseId: 'bench'));
    expect(find.byTooltip('Pause animation'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('frame-0')), findsOneWidget);
    await teardown(tester);
  });
}
