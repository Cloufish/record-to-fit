import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/common/body_map.dart';
import 'package:record_to_fit/ui/common/exercise_image.dart';
import 'package:record_to_fit/ui/routines/routine_editor_screen.dart';

void main() {
  testWidgets('editor rows show the owner photo or the body map', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting();
    late int routineId;
    await tester.runAsync(() async {
      Future<void> ins(String id, List<String> images) => db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: id,
              name: 'Ex $id',
              category: 'strength',
              primaryMuscles: const ['chest'],
              secondaryMuscles: const [],
              instructions: const [],
              images: images,
              setType: SetType.weightReps,
              isCustom: false,
            ),
          );
      await ins('a', const ['file:x/0.jpg', 'file:x/1.jpg']);
      await ins('b', const []);
      final repo = RoutineRepo(db);
      routineId = await repo.create('Push');
      await repo.addExercise(routineId, 'a');
      await repo.addExercise(routineId, 'b');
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
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    final imgs = tester.widgetList<ExerciseImage>(find.byType(ExerciseImage));
    expect(imgs, hasLength(1));
    expect(imgs.single.ref, 'file:x/0.jpg');
    expect(imgs.single.cacheWidth, 168);
    expect(find.byType(BodyMap), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });
}
