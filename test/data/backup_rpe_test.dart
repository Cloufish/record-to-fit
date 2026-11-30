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
          id: 'bench',
          name: 'Bench',
          category: 'strength',
          primaryMuscles: const ['chest'],
          secondaryMuscles: const [],
          instructions: const [],
          images: const [],
          setType: SetType.weightReps,
          isCustom: false,
        ),
      );
  final w = await db
      .into(db.workouts)
      .insert(WorkoutsCompanion.insert(startedAt: DateTime(2026, 3, 1, 10)));
  for (var i = 0; i < 2; i++) {
    await db
        .into(db.workoutSets)
        .insert(
          WorkoutSetsCompanion.insert(
            workoutId: w,
            exerciseId: 'bench',
            exerciseOrder: 0,
            setIndex: i,
            setType: SetType.weightReps,
            weightKg: const Value(80),
            reps: const Value(8),
            rpe: i == 0 ? const Value(8.5) : const Value.absent(),
            completedAt: DateTime(2026, 3, 1, 10, i),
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
    root = Directory.systemTemp.createTempSync('backup_rpe');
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

  Future<List<WorkoutSet>> setsOf(AppDatabase db) => (db.select(
    db.workoutSets,
  )..orderBy([(s) => OrderingTerm.asc(s.setIndex)])).get();

  test('export includes rpe and a round trip restores it', () async {
    await _seed(src);
    final zip = await exportSrc();
    final header = jsonDecode(
      utf8.decode(
        ZipDecoder()
            .decodeBytes(zip.readAsBytesSync())
            .findFile('backup.json')!
            .readBytes()!,
      ),
    ) as Map<String, dynamic>;
    final rows = (header['tables'] as Map)['workout_sets'] as List;
    expect((rows.first as Map)['rpe'], 8.5);

    await importBackup(dst, Directory('${root.path}/docs2')..createSync(), zip);
    final sets = await setsOf(dst);
    expect(sets.map((s) => s.rpe), [8.5, null]);
  });

  test('a v1 backup without an rpe key imports with rpe null', () async {
    await _seed(src);
    final zip = await exportSrc();
    final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    final json = jsonDecode(
      utf8.decode(archive.findFile('backup.json')!.readBytes()!),
    ) as Map<String, dynamic>;
    for (final r in (json['tables'] as Map)['workout_sets'] as List) {
      (r as Map).remove('rpe');
    }
    json['schemaVersion'] = 1;
    final bytes = utf8.encode(jsonEncode(json));
    final v1 = Archive()..add(ArchiveFile('backup.json', bytes.length, bytes));
    final v1Zip = File('${root.path}/v1.zip')
      ..writeAsBytesSync(ZipEncoder().encodeBytes(v1));

    await importBackup(
      dst,
      Directory('${root.path}/docs3')..createSync(),
      v1Zip,
    );
    final sets = await setsOf(dst);
    expect(sets, hasLength(2));
    expect(sets.map((s) => s.weightKg), [80, 80]);
    expect(sets.every((s) => s.rpe == null), isTrue);
  });
}
