import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/routine_import_repo.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/routine_import.dart';
import 'package:record_to_fit/domain/set_type.dart';

void main() {
  late AppDatabase db;
  setUp(() async {
    db = AppDatabase.forTesting();
    for (final (id, name, type) in [
      ('pullups', 'Pullups', SetType.bodyweightReps),
      ('goblet', 'Goblet Squat', SetType.weightReps),
      ('cat', 'Cat Stretch', SetType.bodyweightReps),
    ]) {
      await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: id,
              name: name,
              category: 'strength',
              primaryMuscles: const [],
              secondaryMuscles: const [],
              instructions: const [],
              images: const [],
              setType: type,
              isCustom: false,
            ),
          );
    }
  });
  tearDown(() => db.close());

  Future<ImportPreview> preview(String text) async => resolveImport(
    parseRoutineImport(text),
    exercises: await db.select(db.exercises).get(),
    routines: await RoutineRepo(db).watchAll().first,
  );

  test('the example file becomes three linked routines', () async {
    final p = await preview(
      File('docs/examples/claude-routines-home-gym.yaml').readAsStringSync(),
    );
    expect(p.canImport, isTrue);
    final ids = await applyImport(db, Directory.systemTemp, p);
    expect(ids, hasLength(3));

    final repo = RoutineRepo(db);
    final main = await repo.get(ids[2]);
    expect(main.routine.name, 'Home full body');
    expect(main.routine.timesPerWeek, 3);
    expect(main.items, hasLength(11));
    final lines = linesOf(main);
    expect(
      (lines.first as BlockLine).linked.routine.name,
      'Pre-workout mobility',
    );
    expect(
      (lines.last as BlockLine).linked.routine.name,
      'Post-workout stretch',
    );

    final (pull, pullEx) = main.items[0];
    expect(pullEx.id, 'pullups');
    expect(pull.targetSets, 4);
    expect(pull.targetReps, 8);
    expect(pull.restSeconds, 150);
    final (goblet, _) = main.items[2];
    expect(goblet.targetWeightKg, 16);
    final (lsit, lsitEx) = main.items.last;
    expect(lsitEx.name, 'Parallette L-Sit');
    expect(lsitEx.isCustom, isTrue);
    expect(lsitEx.setType, SetType.timed);
    expect(lsit.targetSeconds, 20);
    expect(lsit.setType, isNull);

    // Cat Stretch is a rep exercise in the library; the file holds it 45 s.
    final warm = await repo.get(ids[0]);
    final (cat, catEx) = warm.items.firstWhere((e) => e.$2.id == 'cat');
    expect(catEx.isCustom, isFalse);
    expect(cat.setType, SetType.timed);
    expect(cat.targetSeconds, 45);

    final stretching = await (db.select(
      db.exercises,
    )..where((e) => e.name.equals('Dead Hang'))).getSingle();
    expect(stretching.category, 'stretching');
    expect(stretching.primaryMuscles, ['lats']);
  });

  test('a failure leaves nothing behind', () async {
    final p = await preview('''
routines:
  - {name: A, lines: [{exercise: Brand New Move, reps: 5}]}
''');
    await expectLater(
      applyImport(
        db,
        Directory.systemTemp,
        p,
        beforeLines: () async => throw StateError('boom'),
      ),
      throwsStateError,
    );
    expect(await db.select(db.routines).get(), isEmpty);
    expect(await db.select(db.exercises).get(), hasLength(3));
  });

  test('refuses a preview with errors', () async {
    final p = await preview('''
routines:
  - {name: A, lines: [{linked_routine: Missing}]}
''');
    expect(() => applyImport(db, Directory.systemTemp, p), throwsStateError);
  });
}
