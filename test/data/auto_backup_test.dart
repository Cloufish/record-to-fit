import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/auto_backup.dart';
import 'package:record_to_fit/data/backup.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/photo_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/platform/backup_folder.dart';

class FakeBackupFolder implements BackupFolder {
  final files = <String, File?>{};
  bool access = true;
  Object? writeError;
  int writes = 0;
  Duration writeDelay = Duration.zero;
  Object? deleteError;

  @override
  Future<String?> pick() async => 'tree://picked';

  @override
  Future<bool> hasAccess(String treeUri) async => access;

  @override
  Future<List<({String name, String uri})>> list(String treeUri) async => [
    for (final n in files.keys) (name: n, uri: 'doc://$n'),
  ];

  @override
  Future<void> write(String treeUri, String name, File source) async {
    writes++;
    await Future<void>.delayed(writeDelay);
    if (writeError != null) throw writeError!;
    // Keep the bytes: the source is a temp file deleted after the run.
    files[name] = File('${source.parent.parent.path}/kept_$name')
      ..writeAsBytesSync(source.readAsBytesSync());
  }

  @override
  Future<void> delete(String docUri) async {
    if (deleteError != null) throw deleteError!;
    files.remove(docUri.substring('doc://'.length));
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late SettingsRepo settings;
  late FakeBackupFolder folder;
  late Directory root;
  late AutoBackup auto;
  final now = DateTime(2026, 11, 24, 9);

  setUp(() async {
    db = AppDatabase.forTesting();
    settings = SettingsRepo(db);
    folder = FakeBackupFolder();
    root = Directory.systemTemp.createTempSync('auto');
    Directory('${root.path}/docs').createSync();
    Directory('${root.path}/cache').createSync();
    auto = AutoBackup(
      db: db,
      appDocs: Directory('${root.path}/docs'),
      tempDir: Directory('${root.path}/cache'),
      settings: settings,
      folder: folder,
    );
  });
  tearDown(() async {
    await db.close();
    root.deleteSync(recursive: true);
  });

  Future<void> enable({DateTime? lastSuccess}) async {
    await settings.setAutoBackupEnabled(true);
    await settings.setAutoBackupFolder('tree://x');
    if (lastSuccess != null) {
      await settings.recordAutoBackupSuccess(lastSuccess);
    }
  }

  test('not due within 7 days', () async {
    await enable(lastSuccess: now.subtract(const Duration(days: 6, hours: 23)));
    expect(await auto.runIfDue(now: now), AutoBackupResult.skipped);
    expect(folder.writes, 0);
  });

  test('due at exactly 7 days', () async {
    await enable(lastSuccess: now.subtract(const Duration(days: 7)));
    expect(await auto.runIfDue(now: now), AutoBackupResult.success);
    expect(folder.writes, 1);
    expect((await settings.autoBackup()).lastSuccess, now);
  });

  test('due when never backed up; writes a dated name', () async {
    await enable();
    expect(await auto.runIfDue(now: now), AutoBackupResult.success);
    expect(folder.files.keys, ['record-to-fit-auto-2026-11-24.zip']);
    // The written file is a valid backup.
    final info = await inspectBackup(folder.files.values.single!);
    expect(info.workouts, 0);
  });

  test('disabled or no folder does not run', () async {
    expect(await auto.runIfDue(now: now), AutoBackupResult.skipped);
    await settings.setAutoBackupEnabled(true);
    expect(await auto.runIfDue(now: now), AutoBackupResult.skipped);
    await settings.setAutoBackupEnabled(false);
    await settings.setAutoBackupFolder('tree://x');
    expect(await auto.runIfDue(now: now), AutoBackupResult.skipped);
    expect(folder.writes, 0);
  });

  test('prunes to the newest 5 auto files and leaves other files', () async {
    for (var d = 1; d <= 6; d++) {
      folder.files['record-to-fit-auto-2026-10-0$d.zip'] = null;
    }
    folder.files['holiday.zip'] = null;
    folder.files['record-to-fit-backup-2026-01-01.zip'] = null;
    await enable();
    await auto.runIfDue(now: now);
    expect(folder.files.keys.toSet(), {
      'record-to-fit-auto-2026-11-24.zip',
      'record-to-fit-auto-2026-10-06.zip',
      'record-to-fit-auto-2026-10-05.zip',
      'record-to-fit-auto-2026-10-04.zip',
      'record-to-fit-auto-2026-10-03.zip',
      'holiday.zip',
      'record-to-fit-backup-2026-01-01.zip',
    });
  });

  test('write failure records the error and keeps lastSuccess', () async {
    final earlier = now.subtract(const Duration(days: 10));
    await enable(lastSuccess: earlier);
    folder.writeError = const FileSystemException('disk full');
    expect(await auto.runIfDue(now: now), AutoBackupResult.failure);
    final s = await settings.autoBackup();
    expect(s.lastError, contains('disk full'));
    expect(s.lastSuccess, earlier);
  });

  test('lost folder access is a recorded failure; success clears it', () async {
    await enable();
    folder.access = false;
    expect(await auto.runIfDue(now: now), AutoBackupResult.failure);
    expect((await settings.autoBackup()).lastError, isNotNull);
    expect(folder.writes, 0);
    folder.access = true;
    expect(await auto.runIfDue(now: now), AutoBackupResult.success);
    expect((await settings.autoBackup()).lastError, isNull);
  });

  test('concurrent calls share one run', () async {
    await enable();
    folder.writeDelay = const Duration(milliseconds: 50);
    final results = await Future.wait([
      auto.runIfDue(now: now),
      auto.runIfDue(now: now),
      auto.runIfDue(now: now),
    ]);
    expect(results, everyElement(AutoBackupResult.success));
    expect(folder.writes, 1);
  });

  test('does not run during an import and leaves its staging alone', () async {
    final photos = PhotoRepo(db, Directory('${root.path}/docs'));
    for (var i = 0; i < 3; i++) {
      final src = File('${root.path}/p$i.jpg')..writeAsBytesSync([i, 1, 2]);
      await photos.add(
        src,
        pose: Pose.front,
        takenAt: DateTime(2026, 3, 1 + i),
      );
    }
    final zip = await exportBackup(db, Directory('${root.path}/docs'), root);
    final dbB = AppDatabase.forTesting();
    addTearDown(dbB.close);
    final docsB = Directory('${root.path}/docsB')..createSync();
    await enable();

    final paused = Completer<void>();
    final release = Completer<void>();
    var first = true;
    final import = importBackup(
      dbB,
      docsB,
      zip,
      afterExtract: () async {
        if (!first) return;
        first = false;
        paused.complete();
        await release.future;
      },
    );
    await paused.future;
    final staging = docsB.listSync().whereType<Directory>().where(
      (d) => d.path.contains('.backup_staging_'),
    );
    expect(staging, hasLength(1));

    expect(await auto.runIfDue(now: now), AutoBackupResult.skipped);
    expect(folder.writes, 0);
    expect(staging.single.existsSync(), isTrue);

    release.complete();
    await import;
    expect(await dbB.select(dbB.progressPhotos).get(), hasLength(3));
    expect(Directory('${docsB.path}/photos').listSync(), hasLength(3));
  });

  test(
    'a failed prune is recorded as a note but the backup succeeded',
    () async {
      for (var d = 1; d <= 6; d++) {
        folder.files['record-to-fit-auto-2026-10-0$d.zip'] = null;
      }
      folder.deleteError = const FileSystemException('read only');
      await enable();
      expect(await auto.runIfDue(now: now), AutoBackupResult.success);
      final s = await settings.autoBackup();
      expect(s.lastSuccess, now);
      expect(s.lastError, contains('old backups'));
    },
  );

  test('a missing photo file fails the run with a clear error', () async {
    final docsDir = Directory('${root.path}/docs');
    final src = File('${root.path}/p.jpg')..writeAsBytesSync([1]);
    await PhotoRepo(
      db,
      docsDir,
    ).add(src, pose: Pose.front, takenAt: DateTime(2026, 3, 1));
    (Directory('${docsDir.path}/photos').listSync().single as File)
        .deleteSync();
    await enable();
    expect(await auto.runIfDue(now: now), AutoBackupResult.failure);
    expect((await settings.autoBackup()).lastError, contains('photo file'));
    expect(folder.writes, 0);
  });

  test('stale work folders are swept at the start of a run', () async {
    final stale = Directory('${root.path}/cache/auto_backup_123')..createSync();
    await enable();
    await auto.runIfDue(now: now);
    expect(stale.existsSync(), isFalse);
  });
}
