// Build-time only: downloads the exercise data from free-exercise-db into
// assets/exercises. Run with `dart run tool/fetch_exercises.dart`.
//
// The dataset's pictures are left out on purpose: they were scraped off the
// internet and are not licensed for reuse (see docs/development.md).
import 'dart:convert';
import 'dart:io';

const _url =
    'https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/dist/exercises.json';
const _out = 'assets/exercises/exercises.json';

Future<void> main() async {
  final client = HttpClient();
  final res = await (await client.getUrl(Uri.parse(_url))).close();
  if (res.statusCode != 200) {
    stderr.writeln('Failed to download exercises.json: ${res.statusCode}');
    exit(1);
  }
  final list = (jsonDecode(await utf8.decodeStream(res)) as List).cast<Map>();
  client.close();

  final out = <Map<String, Object?>>[];
  for (final e in list) {
    final id = e['id'], name = e['name'];
    if (id is! String || id.isEmpty || name is! String || name.isEmpty) {
      continue;
    }
    List<String> strs(String k) => (e[k] as List? ?? const []).cast<String>();
    out.add({
      'id': id,
      'name': name,
      'category': e['category'] ?? 'strength',
      'equipment': e['equipment'],
      'level': e['level'],
      'primaryMuscles': strs('primaryMuscles'),
      'secondaryMuscles': strs('secondaryMuscles'),
      'instructions': strs('instructions'),
      'images': <String>[],
    });
  }
  File(_out).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(out));
  stdout.writeln('exercises: ${out.length}');
}
