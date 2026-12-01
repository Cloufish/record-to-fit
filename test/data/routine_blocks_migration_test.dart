import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/routine_repo.dart';

import 'frozen_schema.dart';

const _rows = [
  "INSERT INTO exercises (id, name, category, primary_muscles, "
      "secondary_muscles, instructions, images, set_type, is_custom) VALUES "
      "('bench', 'Bench', 'strength', '[]', '[]', '[]', '[]', 'weightReps', 0)",
  "INSERT INTO routines (id, name, times_per_week, sort_order) VALUES "
      "(1, 'Push', 2, 0), (2, 'Warm-up', 1, 1)",
  "INSERT INTO routine_exercises (id, routine_id, exercise_id, position, "
      "target_sets, target_reps, target_weight_kg, target_seconds, "
      "rest_seconds) VALUES (1, 1, 'bench', 0, 4, 8, 60.5, NULL, 120)",
];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('routine_blocks_migration');
    file = File('${dir.path}/old.sqlite');
  });

  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> expectMigrated(AppDatabase db) async {
    final routines = await db.select(db.routines).get();
    expect(routines.map((r) => r.name), ['Push', 'Warm-up']);
    final item = (await db.select(db.routineExercises).get()).single;
    expect(item.targetSets, 4);
    expect(item.targetWeightKg, 60.5);
    expect(item.restSeconds, 120);

    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 4);
    final tables = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE name = 'routine_blocks'",
        )
        .get();
    expect(tables, hasLength(1));
    expect(await db.select(db.routineBlocks).get(), isEmpty);

    // The new table is usable and enforces its rules.
    final repo = RoutineRepo(db);
    await repo.addBlock(1, 2);
    expect((await repo.get(1)).blocks.single.$2.routine.name, 'Warm-up');
    expect(() => repo.addBlock(1, 2), throwsArgumentError);
  }

  test(
    'v3 database upgrades to v4 keeping routines, adding the table',
    () async {
      await writeFrozenDatabase(
        file,
        version: 3,
        ddl: frozenSchemaV3,
        inserts: _rows,
      );
      final db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);
      await expectMigrated(db);
    },
  );

  test('v1 database upgrades straight to v4 through every step', () async {
    await writeFrozenDatabase(
      file,
      version: 1,
      ddl: frozenSchemaV1,
      inserts: _rows,
    );
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    await expectMigrated(db);
  });

  test('deleting a routine cascades its blocks in both directions', () async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    final repo = RoutineRepo(db);
    final a = await repo.create('A');
    final b = await repo.create('B');
    final c = await repo.create('C');
    await repo.addBlock(a, b);
    await repo.addBlock(c, b);
    await repo.delete(b);
    expect(await db.select(db.routineBlocks).get(), isEmpty);
    expect((await repo.get(a)).blocks, isEmpty);
  });
}
