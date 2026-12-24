import 'dart:io';

import 'package:drift/drift.dart' show Value;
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

  test('replacing keeps the routine id, history and links to it', () async {
    final repo = RoutineRepo(db);
    final warm = await repo.create('Warm');
    await repo.addExercise(warm, 'cat');
    final main = await repo.create('Main');
    await repo.addBlock(main, warm);
    final w = await db
        .into(db.workouts)
        .insert(
          WorkoutsCompanion.insert(
            startedAt: DateTime(2026, 12, 1),
            routineId: Value(warm),
            routineName: const Value('Warm'),
          ),
        );

    final p = await preview('''
routines:
  - name: warm
    times_per_week: 4
    lines:
      - {exercise: Pullups, sets: 2, reps: 5}
      - {exercise: Goblet Squat, sets: 3, reps: 10, weight_kg: 20}
''');
    final ids = await applyImport(db, Directory.systemTemp, p);
    expect(ids, [warm]);

    final after = await repo.get(warm);
    expect(after.routine.name, 'warm');
    expect(after.routine.timesPerWeek, 4);
    expect([for (final (_, e) in after.items) e.id], ['pullups', 'goblet']);
    expect(after.items[1].$1.targetWeightKg, 20);
    expect(await db.select(db.routines).get(), hasLength(2));
    final mainAfter = await repo.get(main);
    expect(mainAfter.blocks.single.$2.routine.id, warm);
    final workout = await (db.select(
      db.workouts,
    )..where((x) => x.id.equals(w))).getSingle();
    expect(workout.routineId, warm);
  });

  test('refuses a preview with errors', () async {
    final p = await preview('''
routines:
  - {name: A, lines: [{linked_routine: Missing}]}
''');
    expect(() => applyImport(db, Directory.systemTemp, p), throwsStateError);
  });

  test('notes are written to new and noteless exercises only', () async {
    await (db.update(db.exercises)..where((e) => e.id.equals('goblet'))).write(
      const ExercisesCompanion(note: Value('My own cue')),
    );
    final p = await preview('''
routines:
  - name: Notes
    lines:
      - {exercise: Pullups, sets: 3, reps: 8, note: Full hang}
      - {exercise: Goblet Squat, sets: 3, reps: 10, note: Claude cue}
      - {exercise: Wall Sit, sets: 2, seconds_per_set: 40, note: Thighs level}
''');
    await applyImport(db, Directory.systemTemp, p);
    final notes = {
      for (final e in await db.select(db.exercises).get()) e.name: e.note,
    };
    expect(notes['Pullups'], 'Full hang');
    expect(notes['Goblet Squat'], 'My own cue');
    expect(notes['Wall Sit'], 'Thighs level');
    expect(notes['Cat Stretch'], isNull);
  });
}
