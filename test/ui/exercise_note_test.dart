import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/common/exercise_note.dart';

void main() {
  testWidgets('add, edit and remove a note', (t) async {
    final db = AppDatabase.forTesting();
    await t.runAsync(
      () => db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: 'rings',
              name: 'Ring Dips',
              category: 'strength',
              primaryMuscles: const ['chest'],
              secondaryMuscles: const [],
              instructions: const [],
              images: const [],
              setType: SetType.bodyweightReps,
              isCustom: false,
            ),
          ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await t.pump(const Duration(milliseconds: 20));
      }
      await t.pumpAndSettle();
    }

    Future<String?> stored() => t
        .runAsync(() async => (await db.select(db.exercises).getSingle()).note)
        .then((v) => v);

    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(Directory.systemTemp),
        ],
        child: const MaterialApp(
          home: Scaffold(body: ExerciseNote(exerciseId: 'rings')),
        ),
      ),
    );
    await settle();
    expect(find.byKey(const Key('exercise-note-text')), findsNothing);

    await t.tap(find.byKey(const Key('exercise-note-add')));
    await t.pumpAndSettle();
    await t.enterText(
      find.byKey(const Key('exercise-note-field')),
      ' Strap hole 12 ',
    );
    await t.tap(find.byKey(const Key('exercise-note-save')));
    await settle();
    expect(find.text('Strap hole 12'), findsOneWidget);
    expect(await stored(), 'Strap hole 12');

    await t.tap(find.byKey(const Key('exercise-note')));
    await t.pumpAndSettle();
    expect(find.text('Strap hole 12'), findsNWidgets(2));
    await t.tap(find.byKey(const Key('exercise-note-clear')));
    await settle();
    expect(find.byKey(const Key('exercise-note-add')), findsOneWidget);
    expect(await stored(), isNull);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  });
}
