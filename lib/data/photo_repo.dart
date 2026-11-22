import 'dart:io';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'db.dart';

enum Pose {
  front,
  side,
  back;

  String get label => switch (this) {
    Pose.front => 'Front',
    Pose.side => 'Side',
    Pose.back => 'Back',
  };
}

/// Progress photos, stored only in app-private storage under
/// `<appDocs>/photos/<uuid>.jpg`; the DB keeps the path relative to appDocs.
class PhotoRepo {
  PhotoRepo(this._db, this._appDocs, {this.cacheDir});

  final AppDatabase _db;
  final Directory _appDocs;

  /// App cache (`getTemporaryDirectory()`); sources inside it are deleted
  /// after copying. Anything else (e.g. a gallery original) is left alone.
  final Directory? cacheDir;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static String _norm(String path) =>
      File(path).absolute.path.replaceAll(r'\', '/');

  bool _inCache(File f) {
    final c = cacheDir;
    if (c == null) return false;
    final root = _norm(c.path);
    return _norm(f.path).startsWith(root.endsWith('/') ? root : '$root/');
  }

  Future<int> add(
    File source, {
    required Pose pose,
    required DateTime takenAt,
    String? note,
  }) async {
    final rel = 'photos/${const Uuid().v4()}.jpg';
    final dest = File('${_appDocs.path}/$rel');
    dest.parent.createSync(recursive: true);
    await source.copy(dest.path);
    final int id;
    try {
      id = await _db
          .into(_db.progressPhotos)
          .insert(
            ProgressPhotosCompanion.insert(
              takenAt: takenAt,
              pose: pose.name,
              relativePath: rel,
              note: Value(note),
            ),
          );
    } catch (_) {
      if (dest.existsSync()) dest.deleteSync();
      rethrow;
    }
    if (_inCache(source) && source.existsSync()) {
      try {
        source.deleteSync();
      } on FileSystemException {
        // Best effort; the photo is already safely stored.
      }
    }
    return id;
  }

  Future<void> delete(int id) async {
    final row = await (_db.select(
      _db.progressPhotos,
    )..where((p) => p.id.equals(id))).getSingleOrNull();
    if (row == null) return;
    await (_db.delete(_db.progressPhotos)..where((p) => p.id.equals(id))).go();
    final f = fileFor(row);
    if (f.existsSync()) {
      try {
        f.deleteSync();
      } on FileSystemException {
        // Already gone.
      }
    }
  }

  /// Newest first.
  Stream<List<ProgressPhoto>> watchAll() =>
      (_db.select(_db.progressPhotos)..orderBy([
            (p) => OrderingTerm.desc(p.takenAt),
            (p) => OrderingTerm.desc(p.id),
          ]))
          .watch();

  /// Distinct calendar days that have photos, newest first.
  Future<List<DateTime>> datesWithPhotos() async {
    final rows = await (_db.select(
      _db.progressPhotos,
    )..orderBy([(p) => OrderingTerm.desc(p.takenAt)])).get();
    final days = <DateTime>[];
    for (final r in rows) {
      final d = _day(r.takenAt);
      if (days.isEmpty || days.last != d) days.add(d);
    }
    return days;
  }

  /// For each pose, the latest photo of [dayA] and of [dayB] (or null).
  Future<Map<Pose, (ProgressPhoto?, ProgressPhoto?)>> compare(
    DateTime dayA,
    DateTime dayB,
  ) async {
    final a = await _latestPerPose(dayA);
    final b = await _latestPerPose(dayB);
    return {for (final p in Pose.values) p: (a[p], b[p])};
  }

  Future<Map<Pose, ProgressPhoto>> _latestPerPose(DateTime day) async {
    final start = _day(day);
    final end = DateTime(start.year, start.month, start.day + 1);
    final rows =
        await (_db.select(_db.progressPhotos)
              ..where(
                (p) =>
                    p.takenAt.isBiggerOrEqualValue(start) &
                    p.takenAt.isSmallerThanValue(end),
              )
              ..orderBy([
                (p) => OrderingTerm.asc(p.takenAt),
                (p) => OrderingTerm.asc(p.id),
              ]))
            .get();
    final out = <Pose, ProgressPhoto>{};
    for (final r in rows) {
      final pose = Pose.values.where((p) => p.name == r.pose).firstOrNull;
      if (pose != null) out[pose] = r; // ascending, so the last one wins
    }
    return out;
  }

  File fileFor(ProgressPhoto photo) =>
      File('${_appDocs.path}/${photo.relativePath}');
}
