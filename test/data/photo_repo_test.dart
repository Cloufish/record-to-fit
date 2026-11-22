import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/photo_repo.dart';

void main() {
  late AppDatabase db;
  late Directory docs;
  late Directory cache;
  late PhotoRepo repo;

  setUp(() {
    db = AppDatabase.forTesting();
    docs = Directory.systemTemp.createTempSync('docs');
    cache = Directory.systemTemp.createTempSync('cache');
    repo = PhotoRepo(db, docs, cacheDir: cache);
  });
  tearDown(() async {
    await db.close();
    docs.deleteSync(recursive: true);
    cache.deleteSync(recursive: true);
  });

  File src(Directory d, [String n = 'a.jpg']) =>
      File('${d.path}/$n')..writeAsBytesSync([1, 2, 3]);

  test('add copies into private dir and stores relative path', () async {
    final s = src(Directory.systemTemp.createTempSync('gal'));
    final id = await repo.add(
      s,
      pose: Pose.front,
      takenAt: DateTime(2026, 1, 1),
    );
    final p = (await repo.watchAll().first).single;
    expect(p.id, id);
    expect(p.pose, 'front');
    expect(p.relativePath, startsWith('photos/'));
    expect(repo.fileFor(p).existsSync(), isTrue);
    expect(repo.fileFor(p).path, startsWith(docs.path));
    // gallery original is untouched
    expect(s.existsSync(), isTrue);
    s.parent.deleteSync(recursive: true);
  });

  test('add deletes the source only when it is in the cache dir', () async {
    final s = src(cache);
    await repo.add(s, pose: Pose.side, takenAt: DateTime(2026, 1, 1));
    expect(s.existsSync(), isFalse);
  });

  test('failed insert removes the copied file', () async {
    final s = src(cache);
    await db.customStatement('DROP TABLE progress_photos');
    await expectLater(
      repo.add(s, pose: Pose.back, takenAt: DateTime(2026, 1, 1)),
      throwsA(anything),
    );
    final dir = Directory('${docs.path}/photos');
    expect(dir.existsSync() ? dir.listSync() : [], isEmpty);
  });

  test('compare matches poses across two days, latest of day wins', () async {
    final a = DateTime(2026, 1, 1, 9);
    final b = DateTime(2026, 2, 1, 9);
    await repo.add(src(cache, '1.jpg'), pose: Pose.front, takenAt: a);
    await repo.add(src(cache, '2.jpg'), pose: Pose.side, takenAt: a);
    await repo.add(src(cache, '3.jpg'), pose: Pose.front, takenAt: b);
    final latest = await repo.add(
      src(cache, '4.jpg'),
      pose: Pose.front,
      takenAt: b.add(const Duration(hours: 5)),
    );
    await repo.add(src(cache, '5.jpg'), pose: Pose.back, takenAt: b);
    final r = await repo.compare(
      DateTime(2026, 1, 1),
      DateTime(2026, 2, 1, 23),
    );
    expect(r[Pose.front]!.$1, isNotNull);
    expect(r[Pose.front]!.$2!.id, latest);
    expect(r[Pose.side]!.$1, isNotNull);
    expect(r[Pose.side]!.$2, isNull);
    expect(r[Pose.back]!.$1, isNull);
    expect(r[Pose.back]!.$2, isNotNull);
  });

  test('datesWithPhotos returns distinct days newest first', () async {
    await repo.add(
      src(cache, '1.jpg'),
      pose: Pose.front,
      takenAt: DateTime(2026, 1, 1, 8),
    );
    await repo.add(
      src(cache, '2.jpg'),
      pose: Pose.side,
      takenAt: DateTime(2026, 1, 1, 20),
    );
    await repo.add(
      src(cache, '3.jpg'),
      pose: Pose.front,
      takenAt: DateTime(2026, 3, 1),
    );
    expect(await repo.datesWithPhotos(), [
      DateTime(2026, 3, 1),
      DateTime(2026, 1, 1),
    ]);
  });

  test('delete removes file and row, tolerates missing file', () async {
    final id = await repo.add(
      src(cache),
      pose: Pose.front,
      takenAt: DateTime(2026, 1, 1),
    );
    final p = (await repo.watchAll().first).single;
    repo.fileFor(p).deleteSync();
    await repo.delete(id);
    expect(await repo.watchAll().first, isEmpty);
    final id2 = await repo.add(
      src(cache),
      pose: Pose.front,
      takenAt: DateTime(2026, 1, 2),
    );
    final p2 = (await repo.watchAll().first).single;
    await repo.delete(id2);
    expect(repo.fileFor(p2).existsSync(), isFalse);
  });
}
