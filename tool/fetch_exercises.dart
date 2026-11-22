// Build-time only: downloads free-exercise-db and bundles it into
// assets/exercises. Run with `dart run tool/fetch_exercises.dart`.
// Idempotent: already-downloaded images are skipped.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

const _base = 'https://raw.githubusercontent.com/yuhonas/free-exercise-db/main';
const _outDir = 'assets/exercises';
const _maxWidth = 480;
const _quality = 70;

Future<List<int>?> _get(HttpClient c, String url) async {
  for (var attempt = 0; attempt < 3; attempt++) {
    try {
      final req = await c.getUrl(Uri.parse(url));
      final res = await req.close();
      if (res.statusCode == 200) {
        final b = BytesBuilder();
        await for (final chunk in res) {
          b.add(chunk);
        }
        return b.takeBytes();
      }
      await res.drain<void>();
    } catch (_) {}
    await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
  }
  return null;
}

/// Returns true if the image exists on disk afterwards.
Future<bool> _fetchImage(HttpClient c, String src, File dest) async {
  if (dest.existsSync() && dest.lengthSync() > 0) return true;
  final bytes = await _get(c, src);
  if (bytes == null) return false;
  final decoded = img.decodeImage(Uint8List.fromList(bytes));
  if (decoded == null) return false;
  final resized = decoded.width > _maxWidth
      ? img.copyResize(decoded, width: _maxWidth)
      : decoded;
  dest.parent.createSync(recursive: true);
  dest.writeAsBytesSync(img.encodeJpg(resized, quality: _quality));
  return true;
}

Future<void> main() async {
  final client = HttpClient()..maxConnectionsPerHost = 8;
  final raw = await _get(client, '$_base/dist/exercises.json');
  if (raw == null) {
    stderr.writeln('Failed to download exercises.json');
    exit(1);
  }
  final list = (jsonDecode(utf8.decode(raw)) as List).cast<Map>();

  final out = <Map<String, Object?>>[];
  var failed = 0, total = 0;
  final pending = <Future<void>>[];

  Future<void> process(Map e, Map<String, Object?> entry) async {
    final id = e['id'] as String;
    final srcImages = (e['images'] as List? ?? const []).cast<String>();
    final kept = <String>[];
    for (var i = 0; i < srcImages.length; i++) {
      total++;
      final dest = File('$_outDir/img/$id/$i.jpg');
      if (await _fetchImage(client, '$_base/exercises/${srcImages[i]}', dest)) {
        kept.add('asset:$_outDir/img/$id/$i.jpg');
      } else {
        failed++;
      }
    }
    entry['images'] = kept;
  }

  for (final e in list) {
    final id = e['id'], name = e['name'];
    if (id is! String || id.isEmpty || name is! String || name.isEmpty) {
      continue;
    }
    List<String> strs(String k) => (e[k] as List? ?? const []).cast<String>();
    final entry = <String, Object?>{
      'id': id,
      'name': name,
      'category': e['category'] ?? 'strength',
      'equipment': e['equipment'],
      'level': e['level'],
      'primaryMuscles': strs('primaryMuscles'),
      'secondaryMuscles': strs('secondaryMuscles'),
      'instructions': strs('instructions'),
      'images': <String>[],
    };
    out.add(entry);
    pending.add(process(e, entry));
    if (pending.length >= 16) {
      await Future.wait(pending);
      pending.clear();
      stdout.write('\r${out.length}/${list.length}');
    }
  }
  await Future.wait(pending);

  Directory(_outDir).createSync(recursive: true);
  File('$_outDir/exercises.json')
      .writeAsStringSync(const JsonEncoder.withIndent(' ').convert(out));

  var bytes = 0, files = 0;
  for (final f in Directory(_outDir).listSync(recursive: true)) {
    if (f is File) {
      bytes += f.lengthSync();
      files++;
    }
  }
  stdout.writeln(
    '\nexercises: ${out.length}, images referenced: $total, '
    'failed: $failed, files: $files, '
    'size: ${(bytes / 1048576).toStringAsFixed(1)} MB',
  );
  stdout.writeln(
    'REMINDER: every directory under $_outDir/img must be listed under '
    'flutter: assets: in pubspec.yaml (test/assets_manifest_test.dart checks this).',
  );
  client.close();
}
