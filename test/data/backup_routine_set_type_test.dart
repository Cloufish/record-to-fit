import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/backup.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/domain/set_type.dart';

Future<void> _seed(AppDatabase db) async {
  await db
      .into(db.exercises)
      .insert(
        ExercisesCompanion.insert(
          id: 'plank',
          name: 'Plank',
          category: 'strength',
          primaryMuscles: const ['abdominals'],
          secondaryMuscles: const [],
          instructions: const [],
          images: const [],
          setType: SetType.timed,
          isCustom: false,
        ),
      );
  final r = await db
      .into(db.routines)
      .insert(RoutinesCompanion.insert(name: 'Core', sortOrder: 0));
  for (var i = 0; i < 2; i++) {
    await db
        .into(db.routineExercises)
        .insert(
          RoutineExercisesCompanion.insert(
            routineId: r,
            exerciseId: 'plank',
            position: i,
            targetSets: 3,
            targetReps: const Value(12),
            targetSeconds: const Value(45),
            restSeconds: 60,
            setType: i == 0
                ? const Value(SetType.bodyweightReps)
                : const Value.absent(),
          ),
        );
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory root;
  late AppDatabase src;
  late AppDatabase dst;

  setUp(() {
    root = Directory.systemTemp.createTempSync('backup_routine_set_type');
    src = AppDatabase.forTesting();
    dst = AppDatabase.forTesting();
  });
  tearDown(() async {
    await src.close();
    await dst.close();
    root.deleteSync(recursive: true);
  });

  Future<File> exportSrc() async {
    final docs = Directory('${root.path}/docs')..createSync();
    return exportBackup(src, docs, Directory('${root.path}/out'));
  }

  Future<List<RoutineExercise>> itemsOf(AppDatabase db) => (db.select(
    db.routineExercises,
  )..orderBy([(i) => OrderingTerm.asc(i.position)])).get();

  test('a round trip restores the routine line set type', () async {
    await _seed(src);
    final zip = await exportSrc();
    await importBackup(dst, Directory('${root.path}/docs2')..createSync(), zip);
    final items = await itemsOf(dst);
    expect(items.map((i) => i.setType), [SetType.bodyweightReps, null]);
    expect(items.map((i) => i.targetReps), [12, 12]);
    expect(items.map((i) => i.targetSeconds), [45, 45]);
  });

  test('an old backup without a set_type key restores with null', () async {
    await _seed(src);
    final zip = await exportSrc();
    final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    final json = jsonDecode(
      utf8.decode(archive.findFile('backup.json')!.readBytes()!),
    ) as Map<String, dynamic>;
    for (final r in (json['tables'] as Map)['routine_exercises'] as List) {
      (r as Map).remove('set_type');
    }
    json['schemaVersion'] = 2;
    final bytes = utf8.encode(jsonEncode(json));
    final old = Archive()..add(ArchiveFile('backup.json', bytes.length, bytes));
    final oldZip = File('${root.path}/v2.zip')
      ..writeAsBytesSync(ZipEncoder().encodeBytes(old));

    await importBackup(
      dst,
      Directory('${root.path}/docs3')..createSync(),
      oldZip,
    );
    final items = await itemsOf(dst);
    expect(items, hasLength(2));
    expect(items.map((i) => i.targetSeconds), [45, 45]);
    expect(items.every((i) => i.setType == null), isTrue);
  });
}
