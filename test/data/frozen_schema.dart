import 'dart:io';

import 'package:drift/backends.dart' show QueryExecutorUser;
import 'package:drift/drift.dart' show OpeningDetails, QueryExecutor;
import 'package:drift/native.dart';

/// Literal DDL of the shipped schemas, copied from what drift generated for
/// each release. Migration tests build old databases from these frozen
/// statements, never from the current `AppDatabase`, so they keep describing
/// what real installs look like however the schema evolves.

const _exercises =
    'CREATE TABLE "exercises" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, '
    '"category" TEXT NOT NULL, "equipment" TEXT NULL, "level" TEXT NULL, '
    '"primary_muscles" TEXT NOT NULL, "secondary_muscles" TEXT NOT NULL, '
    '"instructions" TEXT NOT NULL, "images" TEXT NOT NULL, '
    '"set_type" TEXT NOT NULL, "is_custom" INTEGER NOT NULL CHECK '
    '("is_custom" IN (0, 1)), "archived" INTEGER NOT NULL DEFAULT 0 CHECK '
    '("archived" IN (0, 1)), PRIMARY KEY ("id"))';

const _routines =
    'CREATE TABLE "routines" ("id" INTEGER NOT NULL PRIMARY KEY '
    'AUTOINCREMENT, "name" TEXT NOT NULL, "times_per_week" INTEGER NOT NULL '
    'DEFAULT 1, "sort_order" INTEGER NOT NULL)';

/// `routine_exercises` as shipped in v1 and v2 (no `set_type`).
const _routineExercisesV1 =
    'CREATE TABLE "routine_exercises" ("id" INTEGER NOT NULL PRIMARY KEY '
    'AUTOINCREMENT, "routine_id" INTEGER NOT NULL REFERENCES routines (id) '
    'ON DELETE CASCADE, "exercise_id" TEXT NOT NULL REFERENCES exercises '
    '(id), "position" INTEGER NOT NULL, "target_sets" INTEGER NOT NULL, '
    '"target_reps" INTEGER NULL, "target_weight_kg" REAL NULL, '
    '"target_seconds" INTEGER NULL, "rest_seconds" INTEGER NOT NULL)';

/// v3 added `set_type` as the last column.
const _routineExercisesV3 =
    'CREATE TABLE "routine_exercises" ("id" INTEGER NOT NULL PRIMARY KEY '
    'AUTOINCREMENT, "routine_id" INTEGER NOT NULL REFERENCES routines (id) '
    'ON DELETE CASCADE, "exercise_id" TEXT NOT NULL REFERENCES exercises '
    '(id), "position" INTEGER NOT NULL, "target_sets" INTEGER NOT NULL, '
    '"target_reps" INTEGER NULL, "target_weight_kg" REAL NULL, '
    '"target_seconds" INTEGER NULL, "rest_seconds" INTEGER NOT NULL, '
    '"set_type" TEXT NULL)';

const _workouts =
    'CREATE TABLE "workouts" ("id" INTEGER NOT NULL PRIMARY KEY '
    'AUTOINCREMENT, "routine_id" INTEGER NULL REFERENCES routines (id) ON '
    'DELETE SET NULL, "routine_name" TEXT NULL, "started_at" INTEGER NOT '
    'NULL, "finished_at" INTEGER NULL, "note" TEXT NULL)';

const _workoutSetsV1 =
    'CREATE TABLE "workout_sets" ("id" INTEGER NOT NULL PRIMARY KEY '
    'AUTOINCREMENT, "workout_id" INTEGER NOT NULL REFERENCES workouts (id) '
    'ON DELETE CASCADE, "exercise_id" TEXT NOT NULL REFERENCES exercises '
    '(id), "exercise_order" INTEGER NOT NULL, "set_index" INTEGER NOT NULL, '
    '"set_type" TEXT NOT NULL, "weight_kg" REAL NULL, "reps" INTEGER NULL, '
    '"seconds" INTEGER NULL, "is_warmup" INTEGER NOT NULL DEFAULT 0 CHECK '
    '("is_warmup" IN (0, 1)), "completed_at" INTEGER NOT NULL)';

/// v2 added `rpe` as the last column.
const _workoutSetsV2 =
    'CREATE TABLE "workout_sets" ("id" INTEGER NOT NULL PRIMARY KEY '
    'AUTOINCREMENT, "workout_id" INTEGER NOT NULL REFERENCES workouts (id) '
    'ON DELETE CASCADE, "exercise_id" TEXT NOT NULL REFERENCES exercises '
    '(id), "exercise_order" INTEGER NOT NULL, "set_index" INTEGER NOT NULL, '
    '"set_type" TEXT NOT NULL, "weight_kg" REAL NULL, "reps" INTEGER NULL, '
    '"seconds" INTEGER NULL, "is_warmup" INTEGER NOT NULL DEFAULT 0 CHECK '
    '("is_warmup" IN (0, 1)), "completed_at" INTEGER NOT NULL, "rpe" REAL '
    'NULL)';

const _unchangedTail = [
  'CREATE TABLE "measurement_types" ("id" INTEGER NOT NULL PRIMARY KEY '
      'AUTOINCREMENT, "name" TEXT NOT NULL, "unit" TEXT NOT NULL, '
      '"is_body_weight" INTEGER NOT NULL DEFAULT 0 CHECK ("is_body_weight" '
      'IN (0, 1)), "sort_order" INTEGER NOT NULL, "active" INTEGER NOT NULL '
      'DEFAULT 1 CHECK ("active" IN (0, 1)))',
  'CREATE TABLE "measurements" ("id" INTEGER NOT NULL PRIMARY KEY '
      'AUTOINCREMENT, "type_id" INTEGER NOT NULL REFERENCES measurement_types '
      '(id) ON DELETE CASCADE, "value" REAL NOT NULL, "taken_at" INTEGER NOT '
      'NULL)',
  'CREATE TABLE "progress_photos" ("id" INTEGER NOT NULL PRIMARY KEY '
      'AUTOINCREMENT, "taken_at" INTEGER NOT NULL, "pose" TEXT NOT NULL, '
      '"relative_path" TEXT NOT NULL, "note" TEXT NULL)',
  'CREATE TABLE "settings" ("key" TEXT NOT NULL, "value" TEXT NOT NULL, '
      'PRIMARY KEY ("key"))',
  'CREATE TABLE "plan_versions" ("id" INTEGER NOT NULL PRIMARY KEY '
      'AUTOINCREMENT, "effective_from" TEXT NOT NULL)',
  'CREATE TABLE "plan_version_days" ("version_id" INTEGER NOT NULL '
      'REFERENCES plan_versions (id) ON DELETE CASCADE, "weekday" INTEGER NOT '
      'NULL, "planned" INTEGER NOT NULL CHECK ("planned" IN (0, 1)), '
      '"routine_id" INTEGER NULL REFERENCES routines (id) ON DELETE SET NULL, '
      'PRIMARY KEY ("version_id", "weekday"))',
  'CREATE TABLE "day_overrides" ("date" TEXT NOT NULL, "kind" TEXT NOT NULL, '
      '"routine_id" INTEGER NULL REFERENCES routines (id) ON DELETE SET NULL, '
      '"free_skip" INTEGER NOT NULL DEFAULT 0 CHECK ("free_skip" IN (0, 1)), '
      '"moved" INTEGER NOT NULL DEFAULT 0 CHECK ("moved" IN (0, 1)), PRIMARY '
      'KEY ("date"))',
  'CREATE INDEX workout_sets_workout ON workout_sets (workout_id)',
  'CREATE INDEX workout_sets_exercise ON workout_sets (exercise_id)',
];

List<String> _ddl(
  String workoutSets, [
  String routineExercises = _routineExercisesV1,
]) => [
  _exercises,
  _routines,
  routineExercises,
  _workouts,
  workoutSets,
  ..._unchangedTail,
];

/// Schema v1: the first release, before `workout_sets.rpe`.
final frozenSchemaV1 = _ddl(_workoutSetsV1);

/// Schema v2: v1 plus `workout_sets.rpe`.
final frozenSchemaV2 = _ddl(_workoutSetsV2);

/// Schema v3: v2 plus `routine_exercises.set_type`.
final frozenSchemaV3 = _ddl(_workoutSetsV2, _routineExercisesV3);

class _Opener implements QueryExecutorUser {
  _Opener(this.schemaVersion);

  @override
  final int schemaVersion;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

/// Writes a database file made of [ddl] and [inserts] at `user_version`
/// [version], without involving `AppDatabase`, so no migration runs.
Future<void> writeFrozenDatabase(
  File file, {
  required int version,
  required List<String> ddl,
  List<String> inserts = const [],
}) async {
  final executor = NativeDatabase(
    file,
    setup: (raw) {
      for (final sql in [...ddl, ...inserts]) {
        raw.execute(sql);
      }
      raw.execute('PRAGMA user_version = $version');
    },
  );
  await executor.ensureOpen(_Opener(version));
  await executor.close();
}

const _routineBlocks =
    'CREATE TABLE "routine_blocks" ("id" INTEGER NOT NULL PRIMARY KEY '
    'AUTOINCREMENT, "routine_id" INTEGER NOT NULL REFERENCES routines (id) '
    'ON DELETE CASCADE, "position" INTEGER NOT NULL, "block_routine_id" '
    'INTEGER NOT NULL REFERENCES routines (id) ON DELETE CASCADE, UNIQUE '
    '("routine_id", "block_routine_id"))';

/// Schema v4: v3 plus the `routine_blocks` table.
final frozenSchemaV4 = [...frozenSchemaV3, _routineBlocks];
