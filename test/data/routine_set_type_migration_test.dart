import 'dart:io';

import 'package:drift/drift.dart' show OrderingTerm, Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/set_type.dart';

import 'frozen_schema.dart';

const _rows = [
  "INSERT INTO exercises (id, name, category, primary_muscles, "
      "secondary_muscles, instructions, images, set_type, is_custom) VALUES "
      "('plank', 'Plank', 'strength', '[]', '[]', '[]', '[]', 'timed', 0), "
      "('bench', 'Bench', 'strength', '[]', '[]', '[]', '[]', 'weightReps', 0)",
  "INSERT INTO routines (id, name, times_per_week, sort_order) "
      "VALUES (1, 'Push', 2, 0)",
  "INSERT INTO routine_exercises (id, routine_id, exercise_id, position, "
      "target_sets, target_reps, target_weight_kg, target_seconds, "
      "rest_seconds) VALUES "
      "(1, 1, 'bench', 0, 4, 8, 60.5, NULL, 120), "
      "(2, 1, 'plank', 1, 3, NULL, NULL, 45, 60)",
];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('routine_set_type_migration');
    file = File('${dir.path}/old.sqlite');
  });

  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> expectMigrated(AppDatabase db) async {
    final items = await (db.select(
      db.routineExercises,
    )..orderBy([(i) => OrderingTerm.asc(i.id)])).get();
    expect(items.map((i) => i.id), [1, 2]);
    expect(items[0].exerciseId, 'bench');
    expect(items[0].targetSets, 4);
    expect(items[0].targetReps, 8);
    expect(items[0].targetWeightKg, 60.5);
    expect(items[0].targetSeconds, isNull);
    expect(items[0].restSeconds, 120);
    expect(items[1].exerciseId, 'plank');
    expect(items[1].targetSeconds, 45);
    expect(items[1].restSeconds, 60);
    expect(items.every((i) => i.setType == null), isTrue);
    expect((await db.select(db.routines).get()).single.name, 'Push');

    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 4);

    // The new column is usable.
    await (db.update(db.routineExercises)..where((i) => i.id.equals(2))).write(
      const RoutineExercisesCompanion(setType: Value(SetType.bodyweightReps)),
    );
    expect(
      (await (db.select(
        db.routineExercises,
      )..where((i) => i.id.equals(2))).getSingle()).setType,
      SetType.bodyweightReps,
    );
  }

  test(
    'v2 database upgrades to v3 keeping routine rows, setType null',
    () async {
      await writeFrozenDatabase(
        file,
        version: 2,
        ddl: frozenSchemaV2,
        inserts: _rows,
      );
      final db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);
      await expectMigrated(db);
    },
  );

  test('v1 database upgrades straight to v3 through both steps', () async {
    await writeFrozenDatabase(
      file,
      version: 1,
      ddl: frozenSchemaV1,
      inserts: [
        ..._rows,
        "INSERT INTO workouts (id, started_at) VALUES (1, 1700000000)",
        "INSERT INTO workout_sets (id, workout_id, exercise_id, "
            "exercise_order, set_index, set_type, weight_kg, reps, "
            "is_warmup, completed_at) VALUES "
            "(1, 1, 'bench', 0, 0, 'weightReps', 80.0, 8, 0, 1700000100)",
      ],
    );
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    await expectMigrated(db);
    final set = (await db.select(db.workoutSets).get()).single;
    expect(set.weightKg, 80);
    expect(set.rpe, isNull);
  });

  test('a fresh install has the routine setType column', () async {
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final cols = await db
        .customSelect('PRAGMA table_info(routine_exercises)')
        .get();
    expect(cols.map((c) => c.data['name']), contains('set_type'));
  });
}
