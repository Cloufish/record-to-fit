import 'dart:io';

import 'package:drift/drift.dart' show OrderingTerm, Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';

/// Builds a database file that looks exactly like a schema v1 install: the
/// current schema minus the `rpe` column, `user_version` 1, with real rows.
Future<void> _buildV1(File file) async {
  final db = AppDatabase(NativeDatabase(file));
  await db.customStatement('ALTER TABLE workout_sets DROP COLUMN rpe');
  await db.customStatement(
    "INSERT INTO exercises (id, name, category, primary_muscles, "
    "secondary_muscles, instructions, images, set_type, is_custom) "
    "VALUES ('bench', 'Bench', 'strength', '[]', '[]', '[]', '[]', "
    "'weightReps', 0)",
  );
  await db.customStatement(
    "INSERT INTO workouts (id, started_at) VALUES (1, 1700000000)",
  );
  await db.customStatement(
    "INSERT INTO workout_sets (id, workout_id, exercise_id, exercise_order, "
    "set_index, set_type, weight_kg, reps, is_warmup, completed_at) VALUES "
    "(1, 1, 'bench', 0, 0, 'weightReps', 80.0, 8, 0, 1700000100), "
    "(2, 1, 'bench', 0, 1, 'weightReps', 82.5, 6, 1, 1700000200)",
  );
  await db.customStatement('PRAGMA user_version = 1');
  // Sanity: the fixture really is v1.
  final cols = await db.customSelect('PRAGMA table_info(workout_sets)').get();
  expect(cols.map((c) => c.data['name']), isNot(contains('rpe')));
  expect(
    (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
      'user_version',
    ),
    1,
  );
  await db.close();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('rpe_migration');
    file = File('${dir.path}/v1.sqlite');
  });

  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('v1 database upgrades to v2 keeping every row, rpe null', () async {
    await _buildV1(file);

    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);

    final sets = await (db.select(
      db.workoutSets,
    )..orderBy([(s) => OrderingTerm.asc(s.id)])).get();
    expect(sets.map((s) => s.id), [1, 2]);
    expect(sets[0].weightKg, 80);
    expect(sets[0].reps, 8);
    expect(sets[0].isWarmup, isFalse);
    expect(sets[1].weightKg, 82.5);
    expect(sets[1].isWarmup, isTrue);
    expect(sets.every((s) => s.rpe == null), isTrue);
    expect((await db.select(db.workouts).get()).single.id, 1);
    expect((await db.select(db.exercises).get()).single.id, 'bench');

    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 2);

    // The new column is usable.
    await (db.update(db.workoutSets)..where((s) => s.id.equals(1))).write(
      const WorkoutSetsCompanion(rpe: Value(8.5)),
    );
    expect(
      (await (db.select(
        db.workoutSets,
      )..where((s) => s.id.equals(1))).getSingle()).rpe,
      8.5,
    );
  });

  test('a fresh install is created at v2 with the rpe column', () async {
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final cols = await db.customSelect('PRAGMA table_info(workout_sets)').get();
    expect(cols.map((c) => c.data['name']), contains('rpe'));
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 2);
  });
}
