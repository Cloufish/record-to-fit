import 'dart:io';

const drawingDir = 'assets/exercises/drawings';
const _mapFile = 'lib/data/exercise_drawings.dart';

/// Exercise id to source, from tool/drawings.txt.
Map<String, String> readDrawingList() {
  final uses = <String, String>{};
  for (final line in File('tool/drawings.txt').readAsLinesSync()) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final [id, source] = line.split(' ');
    if (uses.containsKey(id)) throw StateError('$id is listed twice');
    uses[id] = source;
  }
  return uses;
}

/// Writes which exercise shows which files, going by the files that exist.
void writeDrawingMap() {
  final uses = readDrawingList();
  final files = <String, List<String>>{};
  for (final f in Directory(drawingDir).listSync()) {
    final name = f.uri.pathSegments.last;
    if (!name.endsWith('.svg')) continue;
    final frame = name.substring(0, name.length - 4);
    (files[frame.substring(0, frame.length - 2)] ??= []).add(frame);
  }
  final out = StringBuffer()
    ..writeln('// Written by the drawing tools in tool/. Do not edit.')
    ..writeln('// dart format off')
    ..writeln()
    ..writeln('/// The drawings of an exercise, in the order they are played.')
    ..writeln('const exerciseDrawings = <String, List<String>>{');
  for (final id in uses.keys.toList()..sort()) {
    // wg:squat/13 is kept in wg-squat-1 and wg-squat-3.
    final key = uses[id]!.split('/').first.replaceFirst(':', '-');
    final frames = files[key];
    if (frames == null) throw StateError('No files for $id ${uses[id]}');
    out.writeln(
      "  '$id': [${(frames..sort()).map((n) => "'$n'").join(', ')}],",
    );
  }
  out.writeln('};');
  File(_mapFile).writeAsStringSync(out.toString());
}
