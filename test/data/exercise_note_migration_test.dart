import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/exercise_repo.dart';

import 'frozen_schema.dart';

const _rows = [
  "INSERT INTO exercises (id, name, category, primary_muscles, "
      "secondary_muscles, instructions, images, set_type, is_custom) VALUES "
      "('bench', 'Bench', 'strength', '[]', '[]', '[]', '[]', 'weightReps', 0)",
];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('exercise_note_migration');
    file = File('${dir.path}/old.sqlite');
  });

  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  for (final (version, ddl) in [(4, frozenSchemaV4), (1, frozenSchemaV1)]) {
    test('v$version database upgrades to v5 with an empty note', () async {
      await writeFrozenDatabase(
        file,
        version: version,
        ddl: ddl,
        inserts: _rows,
      );
      final db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);
      final bench = (await db.select(db.exercises).get()).single;
      expect(bench.name, 'Bench');
      expect(bench.note, isNull);
      final v = await db.customSelect('PRAGMA user_version').getSingle();
      expect(v.read<int>('user_version'), 5);

      await ExerciseRepo(db, dir).setNote('bench', '  rings at hole 12 ');
      expect(
        (await db.select(db.exercises).getSingle()).note,
        'rings at hole 12',
      );
      await ExerciseRepo(db, dir).setNote('bench', ' ');
      expect((await db.select(db.exercises).getSingle()).note, isNull);
    });
  }
}
