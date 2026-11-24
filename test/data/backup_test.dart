import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/backup.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/exercise_repo.dart';
import 'package:record_to_fit/data/photo_repo.dart';
import 'package:record_to_fit/data/seed.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/domain/units.dart';

Future<int> _count(AppDatabase db, String table) async =>
    (await db.customSelect('SELECT COUNT(*) c FROM "$table"').getSingle())
        .read<int>('c');

Future<void> _addWorkout(AppDatabase db, String exerciseId, double kg) async {
  final w = await db
      .into(db.workouts)
      .insert(WorkoutsCompanion.insert(startedAt: DateTime(2026, 3, 1, 10)));
  for (var i = 0; i < 3; i++) {
    await db
        .into(db.workoutSets)
        .insert(
          WorkoutSetsCompanion.insert(
            workoutId: w,
            exerciseId: exerciseId,
            exerciseOrder: 0,
            setIndex: i,
            setType: SetType.weightReps,
            weightKg: Value(kg + i),
            reps: const Value(8),
            completedAt: DateTime(2026, 3, 1, 10, i),
          ),
        );
  }
}

Future<void> _addExercise(AppDatabase db, String id) => db
    .into(db.exercises)
    .insert(
      ExercisesCompanion.insert(
        id: id,
        name: id,
        category: 'strength',
        primaryMuscles: const ['chest'],
        secondaryMuscles: const [],
        instructions: const [],
        images: const [],
        setType: SetType.weightReps,
        isCustom: false,
      ),
    );

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late Directory docs;
  late Directory out;
  late List<Directory> made;

  Directory tmp(String n) {
    final d = Directory.systemTemp.createTempSync(n);
    made.add(d);
    return d;
  }

  setUp(() {
    made = [];
    db = AppDatabase.forTesting();
    docs = tmp('docs');
    out = tmp('out');
  });
  tearDown(() async {
    await db.close();
    for (final d in made) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  });

  File zipOf(Map<String, List<int>> files) {
    final a = Archive();
    files.forEach((k, v) => a.add(ArchiveFile(k, v.length, v)));
    return File('${tmp('z').path}/b.zip')
      ..writeAsBytesSync(ZipEncoder().encodeBytes(a));
  }

  test('export then import round-trips everything', () async {
    await _addExercise(db, 'bench');
    await _addWorkout(db, 'bench', 50);
    await db
        .into(db.routines)
        .insert(RoutinesCompanion.insert(name: 'Push', sortOrder: 0));
    await db
        .into(db.measurements)
        .insert(
          MeasurementsCompanion.insert(
            typeId: 1,
            value: 80.5,
            takenAt: DateTime(2026, 3, 1),
          ),
        );
    final srcPhoto = File('${tmp('s').path}/p.jpg')
      ..writeAsBytesSync([9, 8, 7]);
    await PhotoRepo(
      db,
      docs,
    ).add(srcPhoto, pose: Pose.front, takenAt: DateTime(2026, 3, 1));
    final srcEx = File('${tmp('s').path}/e.jpg')..writeAsBytesSync([4, 5, 6]);
    final customId = await ExerciseRepo(db, docs).createCustom(
      name: 'Odd lift',
      primary: [Muscle.chest],
      setType: SetType.weightReps,
      photoPath: srcEx.path,
    );
    await SettingsRepo(db).setWeightUnit(WeightUnit.lb);
    final zip = await exportBackup(db, docs, out, now: DateTime(2026, 3, 2));
    expect(zip.path, endsWith('record-to-fit-backup-2026-03-02.zip'));

    final dbB = AppDatabase.forTesting();
    addTearDown(dbB.close);
    final docsB = tmp('docsB');
    var hooked = false;
    await importBackup(dbB, docsB, zip, onImported: () async => hooked = true);
    expect(hooked, isTrue);

    for (final t in db.allTables) {
      expect(
        await _count(dbB, t.actualTableName),
        await _count(db, t.actualTableName),
        reason: t.actualTableName,
      );
    }
    final setsA = await db.select(db.workoutSets).get();
    final setsB = await dbB.select(dbB.workoutSets).get();
    expect(
      setsB.map((s) => s.toJson()).toList(),
      setsA.map((s) => s.toJson()).toList(),
    );
    expect(await SettingsRepo(dbB).weightUnit(), WeightUnit.lb);

    final photoB = (await dbB.select(dbB.progressPhotos).get()).single;
    expect(File('${docsB.path}/${photoB.relativePath}').readAsBytesSync(), [
      9,
      8,
      7,
    ]);
    final exB = await ExerciseRepo(dbB, docsB).get(customId);
    final ref = exB.images.single;
    expect(ref, startsWith('file:'));
    expect(
      ref.substring(5).replaceAll(r'\', '/'),
      startsWith(docsB.path.replaceAll(r'\', '/')),
    );
    expect(File(ref.substring(5)).readAsBytesSync(), [4, 5, 6]);
    expect(
      docsB.listSync().map((e) => e.path).where((p) => p.contains('.backup')),
      isEmpty,
    );
  });

  test('export contains every table in db.allTables', () async {
    final zip = await exportBackup(db, docs, out);
    final backupJson = ZipDecoder()
        .decodeBytes(zip.readAsBytesSync())
        .findFile('backup.json')!
        .readBytes()!;
    final json = jsonDecode(utf8.decode(backupJson)) as Map<String, dynamic>;
    expect((json['tables'] as Map).keys.toSet(), {
      for (final t in db.allTables) t.actualTableName,
    });
    expect(json['format'], 'record-to-fit');
    expect(json['version'], backupFormatVersion);
  });

  test('invalid backup leaves existing data and files intact', () async {
    await _addExercise(db, 'bench');
    await _addWorkout(db, 'bench', 40);
    final photo = File('${tmp('s').path}/p.jpg')..writeAsBytesSync([1]);
    await PhotoRepo(
      db,
      docs,
    ).add(photo, pose: Pose.side, takenAt: DateTime(2026));
    final stored = Directory('${docs.path}/photos').listSync().single as File;

    List<int> backupJson({
      int version = 1,
      String format = 'record-to-fit',
      Map<String, Object> tables = const {},
    }) => utf8.encode(
      jsonEncode({
        'format': format,
        'version': version,
        'schemaVersion': 1,
        'exportedAt': DateTime(2026).toIso8601String(),
        'tables': tables,
      }),
    );

    final bad = <String, File>{
      'random bytes': File('${tmp('z').path}/r.zip')
        ..writeAsBytesSync(List.generate(500, (i) => (i * 37) % 256)),
      'no backup.json': zipOf({
        'photos/x.jpg': [1],
      }),
      'version 99': zipOf({'backup.json': backupJson(version: 99)}),
      'format other': zipOf({'backup.json': backupJson(format: 'other')}),
      'missing photo': zipOf({
        'backup.json': backupJson(
          tables: {
            'progress_photos': [
              {
                'id': 1,
                'taken_at': 1,
                'pose': 'front',
                'relative_path': 'photos/gone.jpg',
                'note': null,
              },
            ],
          },
        ),
      }),
      // Passes inspection but fails mid-transaction (unknown column).
      'bad row': zipOf({
        'backup.json': backupJson(
          tables: {
            'workouts': [
              {'nope': 1},
            ],
          },
        ),
      }),
    };
    for (final e in bad.entries) {
      if (e.key == 'bad row') {
        await expectLater(importBackup(db, docs, e.value), throwsA(anything));
      } else {
        await expectLater(
          importBackup(db, docs, e.value),
          throwsA(isA<BackupException>()),
          reason: e.key,
        );
      }
      expect(await _count(db, 'workouts'), 1, reason: e.key);
      expect(await _count(db, 'workout_sets'), 3, reason: e.key);
      expect(await _count(db, 'progress_photos'), 1, reason: e.key);
      expect(stored.existsSync(), isTrue, reason: e.key);
      expect(stored.readAsBytesSync(), [1], reason: e.key);
    }
    expect(
      docs.listSync().map((e) => e.path).where((p) => p.contains('.backup')),
      isEmpty,
    );
  });

  test('import replaces, not merges', () async {
    await _addExercise(db, 'bench');
    await _addWorkout(db, 'bench', 100); // Y
    final zip = await exportBackup(db, docs, out);

    final dbB = AppDatabase.forTesting();
    addTearDown(dbB.close);
    final docsB = tmp('docsB');
    await _addExercise(dbB, 'squat');
    await _addWorkout(dbB, 'squat', 10); // X
    await _addWorkout(dbB, 'squat', 20);
    File('${docsB.path}/photos/old.jpg')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([1]);

    await importBackup(dbB, docsB, zip);
    expect(await _count(dbB, 'workouts'), 1);
    expect(await _count(dbB, 'workout_sets'), 3);
    final ids = await dbB.select(dbB.exercises).map((e) => e.id).get();
    expect(ids, ['bench']);
    expect(File('${docsB.path}/photos/old.jpg').existsSync(), isFalse);
  });

  test('inspectBackup reports counts', () async {
    await _addExercise(db, 'bench');
    await _addWorkout(db, 'bench', 50);
    final info = await inspectBackup(await exportBackup(db, docs, out));
    expect(info.workouts, 1);
    expect(info.sets, 3);
    expect(info.photos, 0);
    expect(info.exportedAt, isNotNull);
  });

  test('failed directory swap rolls back and still reports', () async {
    await _addExercise(db, 'bench');
    await _addWorkout(db, 'bench', 100);
    final zip = await exportBackup(db, docs, out);

    final dbB = AppDatabase.forTesting();
    addTearDown(dbB.close);
    final docsB = tmp('docsB');
    final oldFile = File('${docsB.path}/custom_exercises/keep.jpg')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([7]);
    File('${docsB.path}/photos/old.jpg')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([1]);
    var hooked = false;
    final result = await importBackup(
      dbB,
      docsB,
      zip,
      onImported: () async => hooked = true,
      renameDir: (from, to) {
        if (from.path.endsWith('custom_exercises') &&
            from.path.contains('.backup_staging_')) {
          throw const FileSystemException('forced');
        }
        from.renameSync(to);
      },
    );
    expect(result.warnings, hasLength(1));
    expect(hooked, isTrue);
    expect(await _count(dbB, 'workouts'), 1); // DB replaced
    expect(oldFile.readAsBytesSync(), [7]); // live dir rolled back
    expect(File('${docsB.path}/photos/old.jpg').existsSync(), isFalse);
    expect(Directory('${docsB.path}/photos').existsSync(), isTrue);
    expect(
      docsB.listSync().map((e) => e.path).where((p) => p.contains('.backup')),
      isEmpty,
    );
  });

  test('post-import hook failure is a warning, not an exception', () async {
    final zip = await exportBackup(db, docs, out);
    final result = await importBackup(
      db,
      docs,
      zip,
      onImported: () async => throw StateError('boom'),
    );
    expect(result.warnings, hasLength(1));
  });

  test('rejects paths outside photos/ and custom_exercises/', () async {
    final bad = zipOf({
      'backup.json': utf8.encode(
        jsonEncode({
          'format': 'record-to-fit',
          'version': 1,
          'tables': {
            'progress_photos': [
              {'relative_path': '../evil.jpg'},
            ],
          },
        }),
      ),
      '../evil.jpg': [1],
    });
    await expectLater(inspectBackup(bad), throwsA(isA<BackupException>()));
  });

  test('library exercises missing from the backup are re-seeded', () async {
    await _addExercise(db, 'bench');
    final zip = await exportBackup(db, docs, out);
    await importBackup(
      db,
      docs,
      zip,
      onImported: () => seedLibrary(
        db,
        jsonEncode([
          {
            'id': 'newer',
            'name': 'Newer',
            'category': 'strength',
            'primaryMuscles': ['chest'],
          },
        ]),
      ).then((_) {}),
    );
    final ids = (await db.select(db.exercises).get()).map((e) => e.id).toSet();
    expect(ids, {'bench', 'newer'});
  });

  test('streams a backup with 50 photos through export and import', () async {
    final repo = PhotoRepo(db, docs);
    final sent = <List<int>>[];
    for (var i = 0; i < 50; i++) {
      final bytes = List<int>.generate(20000, (j) => (i * 31 + j * 7) % 256);
      sent.add(bytes);
      final src = File('${tmp('s').path}/p$i.jpg')..writeAsBytesSync(bytes);
      await repo.add(
        src,
        pose: Pose.front,
        takenAt: DateTime(2026, 3, 1 + i % 20),
      );
    }
    final zip = await exportBackup(db, docs, out, now: DateTime(2026, 3, 2));
    expect((await inspectBackup(zip)).photos, 50);

    final dbB = AppDatabase.forTesting();
    addTearDown(dbB.close);
    final docsB = tmp('docsB');
    await importBackup(dbB, docsB, zip);
    final rows = await dbB.select(dbB.progressPhotos).get();
    expect(rows, hasLength(50));
    final got = [
      for (final r in rows)
        File('${docsB.path}/${r.relativePath}').readAsBytesSync(),
    ];
    for (final b in sent) {
      expect(
        got.where((g) => g.length == b.length && _same(g, b)),
        hasLength(1),
      );
    }
  });

  test('export reads every table from one snapshot', () async {
    await _addExercise(db, 'bench');
    Future<void>? pending;
    var started = false;
    final zip = await exportBackup(
      db,
      docs,
      out,
      beforeTableRead: (table) async {
        if (started) return;
        started = true;
        // A write landing mid-export must wait for the export's transaction.
        pending = Zone.root.run(() => _addExercise(db, 'squat'));
      },
    );
    expect((await inspectBackup(zip)).workouts, 0);
    final dbB = AppDatabase.forTesting();
    addTearDown(dbB.close);
    await importBackup(dbB, tmp('docsB'), zip);
    final ids = (await dbB.select(dbB.exercises).get()).map((e) => e.id);
    expect(ids, ['bench']);
    await pending;
    expect(await _count(db, 'exercises'), 2);
  });

  test(
    'a photo deleted after the snapshot fails the export, no zip left',
    () async {
      final src = File('${tmp('s').path}/p.jpg')..writeAsBytesSync([1, 2, 3]);
      await PhotoRepo(
        db,
        docs,
      ).add(src, pose: Pose.front, takenAt: DateTime(2026, 3, 1));
      final photo = Directory('${docs.path}/photos').listSync().single as File;
      await expectLater(
        exportBackup(db, docs, out, beforeZip: () async => photo.deleteSync()),
        throwsA(isA<BackupException>()),
      );
      expect(out.existsSync() ? out.listSync() : const [], isEmpty);
    },
  );
}

bool _same(List<int> a, List<int> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
