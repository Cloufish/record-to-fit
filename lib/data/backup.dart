import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart';

import 'db.dart';

const backupFormatVersion = 1;
const _formatName = 'record-to-fit';
const _fileDirs = ['photos', 'custom_exercises'];

class BackupException implements Exception {
  BackupException(this.message);

  final String message;

  @override
  String toString() => 'BackupException: $message';
}

class BackupInfo {
  const BackupInfo({
    required this.workouts,
    required this.sets,
    required this.photos,
    required this.measurements,
    required this.exportedAt,
  });

  final int workouts;
  final int sets;
  final int photos;
  final int measurements;
  final DateTime? exportedAt;
}

String _norm(String p) => p.replaceAll(r'\', '/');

bool _isAbsolute(String p) =>
    p.startsWith('/') || RegExp(r'^[A-Za-z]:/').hasMatch(p);

/// Rewrites `file:` image refs inside an Exercises.images JSON string.
String _mapImages(String json, String Function(String path) f) {
  final list = (jsonDecode(json) as List).cast<String>();
  return jsonEncode([
    for (final s in list)
      s.startsWith('file:') ? 'file:${f(s.substring(5))}' : s,
  ]);
}

/// Path as stored in a backup: relative to appDocs (`custom_exercises/x.jpg`).
/// An absolute path outside [appDocs] is reduced to its file name.
String _toRelative(String path, Directory appDocs) {
  final root = _norm(appDocs.path);
  final p = _norm(path);
  if (p.startsWith('$root/')) return p.substring(root.length + 1);
  if (_isAbsolute(p)) {
    return 'custom_exercises/${p.substring(p.lastIndexOf('/') + 1)}';
  }
  return p;
}

String _toAbsolute(String path, Directory appDocs) =>
    '${_norm(appDocs.path)}/${_toRelative(path, appDocs)}';

Future<File> exportBackup(
  AppDatabase db,
  Directory appDocs,
  Directory outDir, {
  DateTime? now,
}) async {
  final stamp = now ?? DateTime.now();
  cleanupBackupLeftovers(appDocs);
  final tables = <String, Object>{};
  for (final t in db.allTables) {
    final name = t.actualTableName;
    final rows = await db.customSelect('SELECT * FROM "$name"').get();
    tables[name] = [
      for (final r in rows)
        {
          ...r.data,
          if (name == 'exercises')
            'images': _mapImages(
              r.data['images'] as String,
              (p) => _toRelative(p, appDocs),
            ),
        },
    ];
  }
  final jsonBytes = utf8.encode(
    jsonEncode({
      'format': _formatName,
      'version': backupFormatVersion,
      'schemaVersion': db.schemaVersion,
      'exportedAt': stamp.toUtc().toIso8601String(),
      'tables': tables,
    }),
  );
  outDir.createSync(recursive: true);
  String two(int n) => n.toString().padLeft(2, '0');
  final file = File(
    '${outDir.path}/record-to-fit-backup-'
    '${stamp.year}-${two(stamp.month)}-${two(stamp.day)}.zip',
  );
  // Entries are streamed from disk into the zip, so photos are never held in
  // memory all at once.
  final encoder = ZipFileEncoder()..create(file.path);
  try {
    encoder.addArchiveFile(ArchiveFile.bytes('backup.json', jsonBytes));
    for (final dirName in _fileDirs) {
      final dir = Directory('${appDocs.path}/$dirName');
      if (!dir.existsSync()) continue;
      for (final f in dir.listSync(recursive: true).whereType<File>()) {
        await encoder.addFile(f, _toRelative(f.path, appDocs));
      }
    }
  } catch (_) {
    try {
      await encoder.close();
    } catch (_) {}
    if (file.existsSync()) file.deleteSync();
    rethrow;
  }
  await encoder.close();
  return file;
}

class _Opened {
  _Opened(this.archive, this.input, this.tables, this.info);

  final Archive archive;
  final InputFileStream input;
  final Map<String, List<Map<String, Object?>>> tables;
  final BackupInfo info;

  Future<void> close() async {
    try {
      await input.close();
    } catch (_) {}
  }
}

Future<_Opened> _open(File zip) async {
  final input = InputFileStream(zip.path);
  try {
    return await _openStream(input);
  } catch (_) {
    try {
      await input.close();
    } catch (_) {}
    rethrow;
  }
}

Future<_Opened> _openStream(InputFileStream input) async {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeStream(input);
  } catch (_) {
    throw BackupException('This file is not a valid backup (not a zip).');
  }
  final entry = archive.findFile('backup.json');
  if (entry == null) {
    throw BackupException('This zip is not a backup (backup.json missing).');
  }
  final Map<String, dynamic> root;
  final Map<String, List<Map<String, Object?>>> tables;
  try {
    root = jsonDecode(utf8.decode(entry.readBytes()!)) as Map<String, dynamic>;
    if (root['format'] != _formatName) {
      throw BackupException('This is not a record-to-fit backup.');
    }
    final version = root['version'];
    if (version is! int) throw const FormatException('version');
    if (version > backupFormatVersion) {
      throw BackupException(
        'This backup was made by a newer app version ($version). '
        'Update the app first.',
      );
    }
    tables = {
      for (final e in (root['tables'] as Map<String, dynamic>).entries)
        e.key: [
          for (final r in e.value as List) Map<String, Object?>.from(r as Map),
        ],
    };
  } on BackupException {
    rethrow;
  } catch (_) {
    throw BackupException('The backup data is damaged.');
  }

  final present = {
    for (final f in archive.files)
      if (f.isFile) _norm(f.name),
  };
  void need(String rel, String dir) {
    if (!rel.startsWith('$dir/') || rel.split('/').contains('..')) {
      throw BackupException('The backup contains an invalid path: $rel');
    }
    if (!present.contains(rel)) {
      throw BackupException('The backup is missing a file: $rel');
    }
  }

  try {
    for (final r in tables['progress_photos'] ?? const []) {
      need(_norm(r['relative_path'] as String), 'photos');
    }
    for (final r in tables['exercises'] ?? const []) {
      for (final s in (jsonDecode(r['images'] as String) as List)) {
        if ((s as String).startsWith('file:')) {
          need(
            _toRelative(s.substring(5), Directory('/none')),
            'custom_exercises',
          );
        }
      }
    }
  } on BackupException {
    rethrow;
  } catch (_) {
    throw BackupException('The backup data is damaged.');
  }

  final exportedAt = DateTime.tryParse('${root['exportedAt']}');
  return _Opened(
    archive,
    input,
    tables,
    BackupInfo(
      workouts: tables['workouts']?.length ?? 0,
      sets: tables['workout_sets']?.length ?? 0,
      photos: tables['progress_photos']?.length ?? 0,
      measurements: tables['measurements']?.length ?? 0,
      exportedAt: exportedAt?.toLocal(),
    ),
  );
}

Future<BackupInfo> inspectBackup(File zip) async {
  final opened = await _open(zip);
  try {
    return opened.info;
  } finally {
    await opened.close();
  }
}

/// Parents before children, from the live schema's foreign keys.
Future<List<String>> _insertOrder(AppDatabase db) async {
  final names = [for (final t in db.allTables) t.actualTableName];
  final deps = <String, Set<String>>{};
  for (final n in names) {
    final fks = await db.customSelect('PRAGMA foreign_key_list("$n")').get();
    deps[n] = {
      for (final r in fks)
        if (r.data['table'] != n) r.data['table'] as String,
    };
  }
  final order = <String>[];
  final done = <String>{};
  while (order.length < names.length) {
    final next = names
        .where((n) => !done.contains(n) && deps[n]!.every(done.contains))
        .toList();
    if (next.isEmpty) throw StateError('Foreign key cycle');
    order.addAll(next);
    done.addAll(next);
  }
  return order;
}

/// Replaces all data and files with the backup's. On any failure the DB
/// transaction rolls back and existing files are untouched. [onImported] runs
/// after a successful import (hook for e.g. re-seeding or rescheduling).
Future<ImportResult> importBackup(
  AppDatabase db,
  Directory appDocs,
  File zip, {
  Future<void> Function()? onImported,

  /// Test seam for forcing directory-swap failures.
  void Function(Directory from, String to)? renameDir,
}) async {
  final opened = await _open(zip);
  final rename = renameDir ?? (Directory d, String to) => d.renameSync(to);
  final warnings = <String>[];
  cleanupBackupLeftovers(appDocs);
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final staging = Directory('${appDocs.path}/.backup_staging_$stamp')
    ..createSync(recursive: true);
  try {
    final root = _norm(staging.absolute.path);
    for (final f in opened.archive.files) {
      if (!f.isFile || f.name == 'backup.json') continue;
      final name = _norm(f.name);
      final parts = name.split('/');
      if (!_fileDirs.contains(parts.first) || parts.contains('..')) continue;
      final out = File('$root/$name')..parent.createSync(recursive: true);
      final sink = OutputFileStream(out.path);
      try {
        f.writeContent(sink);
      } finally {
        await sink.close();
      }
    }
    for (final d in _fileDirs) {
      Directory('$root/$d').createSync(recursive: true);
    }

    final order = await _insertOrder(db);
    await db.transaction(() async {
      for (final n in order.reversed) {
        await db.customStatement('DELETE FROM "$n"');
      }
      for (final n in order) {
        for (final row in opened.tables[n] ?? const []) {
          final data = Map<String, Object?>.from(row);
          if (n == 'exercises') {
            data['images'] = _mapImages(
              data['images'] as String,
              (p) => _toAbsolute(p, appDocs),
            );
          }
          final cols = data.keys.toList();
          await db.customInsert(
            'INSERT INTO "$n" (${cols.map((c) => '"$c"').join(',')}) '
            'VALUES (${List.filled(cols.length, '?').join(',')})',
            variables: [for (final c in cols) Variable<Object>(data[c])],
          );
        }
      }
    });

    // The DB is committed; from here on nothing throws. Problems are reported
    // as warnings so the caller can still restart the app.
    for (final d in _fileDirs) {
      final live = Directory('${appDocs.path}/$d');
      final old = Directory('${appDocs.path}/.backup_old_${stamp}_$d');
      try {
        if (live.existsSync()) rename(live, old.path);
        try {
          rename(Directory('$root/$d'), live.path);
        } catch (_) {
          if (!live.existsSync() && old.existsSync()) rename(old, live.path);
          rethrow;
        }
      } catch (_) {
        warnings.add('the $d files could not be replaced');
      }
      try {
        if (old.existsSync()) old.deleteSync(recursive: true);
      } catch (_) {}
    }
  } finally {
    await opened.close();
    try {
      if (staging.existsSync()) staging.deleteSync(recursive: true);
    } catch (_) {}
  }
  try {
    await onImported?.call();
  } catch (_) {
    warnings.add('a post-import step failed');
  }
  return ImportResult(warnings);
}

class ImportResult {
  const ImportResult(this.warnings);

  /// Non-fatal problems after the data was already replaced.
  final List<String> warnings;
}

/// Removes staging/old directories left behind by an interrupted import.
void cleanupBackupLeftovers(Directory appDocs) {
  if (!appDocs.existsSync()) return;
  for (final e in appDocs.listSync()) {
    final name = _norm(e.path).split('/').last;
    if (e is Directory &&
        (name.startsWith('.backup_staging_') ||
            name.startsWith('.backup_old_'))) {
      try {
        e.deleteSync(recursive: true);
      } catch (_) {}
    }
  }
}
