import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/backup.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/routine_repo.dart';

Future<(int, int)> _seed(AppDatabase db) async {
  final repo = RoutineRepo(db);
  final push = await repo.create('Push');
  final warm = await repo.create('Warm-up');
  await repo.addBlock(push, warm);
  return (push, warm);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory root;
  late AppDatabase src;
  late AppDatabase dst;

  setUp(() {
    root = Directory.systemTemp.createTempSync('backup_routine_blocks');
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

  test('a v4 backup round-trips its blocks', () async {
    final (push, warm) = await _seed(src);
    final zip = await exportSrc();
    final json = jsonDecode(
      utf8.decode(
        ZipDecoder()
            .decodeBytes(zip.readAsBytesSync())
            .findFile('backup.json')!
            .readBytes()!,
      ),
    ) as Map<String, dynamic>;
    expect((json['tables'] as Map).containsKey('routine_blocks'), isTrue);

    await importBackup(dst, Directory('${root.path}/docs2')..createSync(), zip);
    final blocks = await dst.select(dst.routineBlocks).get();
    expect(blocks, hasLength(1));
    expect(blocks.single.routineId, push);
    expect(blocks.single.blockRoutineId, warm);
    expect((await RoutineRepo(dst).get(push)).blocks, hasLength(1));
  });

  test(
    'a v3 backup without the blocks table restores with no blocks',
    () async {
      await _seed(src);
      final zip = await exportSrc();
      final json = jsonDecode(
        utf8.decode(
          ZipDecoder()
              .decodeBytes(zip.readAsBytesSync())
              .findFile('backup.json')!
              .readBytes()!,
        ),
      ) as Map<String, dynamic>;
      (json['tables'] as Map).remove('routine_blocks');
      json['schemaVersion'] = 3;
      final bytes = utf8.encode(jsonEncode(json));
      final old = Archive()
        ..add(ArchiveFile('backup.json', bytes.length, bytes));
      final oldZip = File('${root.path}/v3.zip')
        ..writeAsBytesSync(ZipEncoder().encodeBytes(old));

      await importBackup(
        dst,
        Directory('${root.path}/docs3')..createSync(),
        oldZip,
      );
      expect(await dst.select(dst.routines).get(), hasLength(2));
      expect(await dst.select(dst.routineBlocks).get(), isEmpty);
    },
  );
}
