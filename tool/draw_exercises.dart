// Draws the exercises that neither open collection has: see tool/draw.
//
//   dart run tool/draw_exercises.dart             all of them, about 4 minutes
//   dart run tool/draw_exercises.dart sit-up+lift only names with one of these
//   dart run tool/draw_exercises.dart sit-up DIR  into another folder, to look
//
// Then list new ones in tool/drawings.txt as own:<name>.
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'draw/pen.dart';
import 'draw/scenes.dart';
import 'drawing_map.dart';

const _credit = 'Drawn for Record to Fit';

Future<void> main(List<String> args) async {
  final only = (args.firstOrNull ?? '').split('+');
  final dir = args.length > 1 ? args[1] : drawingDir;
  final names = [
    for (final n in pictures.keys)
      if (only.any(
        (o) => o.startsWith("=") ? n.startsWith(o.substring(1)) : n.contains(o),
      ))
        n,
  ];
  if (args.isEmpty) {
    for (final f in Directory(drawingDir).listSync()) {
      if (f.uri.pathSegments.last.startsWith('own-')) f.deleteSync();
    }
  }
  final watch = Stopwatch()..start();
  // Some cores are left for whatever else the computer is doing.
  final workers = max(1, min(8, Platform.numberOfProcessors - 4));
  final queue = [...names.reversed];
  await Future.wait([
    for (var i = 0; i < workers; i++)
      () async {
        while (queue.isNotEmpty) {
          final name = queue.removeLast();
          final (files, problems) = await Isolate.run(() => _draw(name));
          for (final p in problems) {
            stdout.writeln('$name: $p');
          }
          for (final (n, svg) in files.indexed) {
            File('$dir/own-$name-${n + 1}.svg').writeAsStringSync(svg);
          }
        }
      }(),
  ]);
  stdout.writeln('${names.length} drawings in ${watch.elapsed.inSeconds} s');
  if (args.length < 2) writeDrawingMap();
}

(List<String>, Set<String>) _draw(String name) {
  final picture = pictures[name]!;
  final stages = picture.stages();
  final paper = stages
      .map((s) => extent(s, picture.eye)!)
      .reduce((a, b) => a.expandedTo(b));
  return (
    [for (final s in stages) draw(s, picture.eye, paper, _credit)],
    {for (final s in stages) ...s.problems},
  );
}
