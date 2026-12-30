// Builds the exercise drawings the app shows, from the two openly licensed
// sets named in tool/drawings.txt.
//
//   git clone https://github.com/everkinetic/data everkinetic
//   git clone https://github.com/bryllim/workout-guide
//   dart run tool/import_drawings.dart <everkinetic> <workout-guide>
//
// It writes assets/exercises/drawings/*.svg, one file per frame, and
// lib/data/exercise_drawings.dart, which says which exercise uses which.
// Both sets are CC BY-SA 4.0, and so are the files made from them: see
// assets/exercises/drawings/LICENSE.md.
import 'dart:io';
import 'dart:math';

import 'drawing_map.dart';
import 'svg_path.dart';

/// The longest side of every drawing, in the units the files are written in.
const _size = 1000.0;

/// Space around the lines, so thickened ones are not cut off.
const _margin = 8.0;

/// How wide the lines should look, in the same units. The sets, and even the
/// frames of one exercise, were drawn with very different pens.
const _pen = 8.0;

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('Usage: import_drawings.dart <everkinetic> <workout-guide>');
    exit(64);
  }
  final sources = {
    for (final source in readDrawingList().values)
      if (!source.startsWith('own:')) source,
  };
  final out = Directory(drawingDir)..createSync(recursive: true);
  for (final f in out.listSync()) {
    if (RegExp(r'[/\\](ek|wg)-[^/\\]*\.svg$').hasMatch(f.path)) f.deleteSync();
  }
  var files = 0, bytes = 0;
  for (final source in sources.toList()..sort()) {
    final set = source.startsWith('ek:')
        ? _everkinetic(args[0], source.substring(3))
        : _workoutGuide(args[1], source.substring(3));
    for (final (name, svg) in _normalise(set)) {
      File('$drawingDir/$name.svg').writeAsStringSync(svg);
      bytes += svg.length;
      files++;
    }
  }
  writeDrawingMap();
  stdout.writeln(
    '${sources.length} drawings, $files files, '
    '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB',
  );
}

class _Frame {
  _Frame(this.name, this.credit, this.steps, {required this.evenOdd});

  final String name;
  final String credit;
  List<PathStep> steps;
  final bool evenOdd;
}

/// The relaxed and the tense pose. The file has the white body first, which is
/// left out, then the lines.
List<_Frame> _everkinetic(String root, String id) {
  final frames = <_Frame>[];
  for (final (i, pose) in const ['relaxation', 'tension'].indexed) {
    final file = File('$root/dist/svg/$id-$pose.svg');
    if (!file.existsSync()) continue;
    final svg = file.readAsStringSync();
    final steps = <PathStep>[];
    for (final g in RegExp(r'<g fill="(#\w+)">(.*?)</g>').allMatches(svg)) {
      if (g[1]!.toLowerCase() == '#fff') continue;
      for (final d in RegExp(r' d="([^"]*)"').allMatches(g[2]!)) {
        steps.addAll(parseSvgPath(d[1]!));
      }
    }
    if (steps.isEmpty) throw StateError('No lines in ${file.path}');
    frames.add(_Frame('ek-$id-${i + 1}', 'Everkinetic', steps, evenOdd: false));
  }
  return frames;
}

/// `slug` for its three frames, `slug/13` for only the first and the last.
List<_Frame> _workoutGuide(String root, String source) {
  final [slug, ...rest] = source.split('/');
  return [
    for (final n in (rest.firstOrNull ?? '123').split(''))
      _Frame(
        'wg-$slug-$n',
        'Workout Guide, Bryl Lim',
        parseSvgPath(
          RegExp(r' d="([^"]*)"').firstMatch(
            File('$root/packages/workout-guide/assets/$slug/frame-$n.svg')
                .readAsStringSync(),
          )![1]!,
        ),
        evenOdd: true,
      ),
  ];
}

/// Crops the frames of one exercise to a shared box, evens out their lines and
/// rounds the numbers.
Iterable<(String, String)> _normalise(List<_Frame> frames) sync* {
  for (final f in frames) {
    f.steps = _withoutSpecks(f.steps);
  }
  if (frames.length == 3) {
    _align(frames[2], [frames[0]]);
    _align(frames[1], [frames[0], frames[2]]);
  }
  final box = _bounds([for (final f in frames) ..._points(f.steps)]);
  final scale = (_size - 2 * _margin) / max(box.width, box.height);
  final width = (box.width * scale + 2 * _margin).ceil();
  final height = (box.height * scale + 2 * _margin).ceil();
  for (final f in frames) {
    final steps = [
      for (final (c, v) in f.steps)
        (
          c,
          [
            for (final (i, n) in v.indexed)
              (n - (i.isEven ? box.left : box.top)) * scale + _margin,
          ],
        ),
    ];
    final (pen, gap) = _lineWidth(steps, width, height, evenOdd: f.evenOdd);
    if (Platform.environment['WIDTHS'] == '1') {
      stdout.writeln(
        '${pen.toStringAsFixed(1)} ${gap.toStringAsFixed(1)} ${f.name}',
      );
    }
    // Hollow lines have to grow at least enough to close up.
    final grow = gap > 0 ? max(gap, _pen - pen) : _pen - pen;
    final rule = f.evenOdd ? ' fill-rule="evenodd"' : '';
    // White takes ink away, so a pen that was too heavy gets thinner.
    final stroke = grow.abs() < 0.4
        ? ''
        : ' stroke="${grow > 0 ? '#111' : '#fff'}"'
              ' stroke-width="${grow.abs().toStringAsFixed(1)}"';
    yield (
      f.name,
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $width $height">'
          '<!-- ${f.credit}, CC BY-SA 4.0, changed -->'
          '<path fill="#111"$rule$stroke d="${_pathData(steps)}"/></svg>\n',
    );
  }
}

/// Moves and resizes [frame] a little, so that what keeps still in the exercise
/// also keeps still when the frames are played. The frames of the Workout Guide
/// were drawn one by one and are a few percent apart.
void _align(_Frame frame, List<_Frame> others) {
  // A coarse picture of the others: which cells of 2 units a line passes.
  const cell = 2.0, cells = 300, offset = 44.0;
  final near = List.filled(cells * cells, 0);
  for (final o in others) {
    for (final p in _dense(o.steps)) {
      final cx = (p.x + offset) ~/ cell, cy = (p.y + offset) ~/ cell;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final x = cx + dx, y = cy + dy;
          if (x < 0 || y < 0 || x >= cells || y >= cells) continue;
          final i = y * cells + x;
          near[i] = max(near[i], dx == 0 && dy == 0 ? 2 : 1);
        }
      }
    }
  }
  final dense = _dense(frame.steps);
  final step = max(1, dense.length ~/ 900);
  final sample = [for (var i = 0; i < dense.length; i += step) dense[i]];
  int score(double s, double dx, double dy) {
    var n = 0;
    for (final p in sample) {
      final x = (p.x - 256) * s + 256 + dx + offset;
      final y = (p.y - 256) * s + 256 + dy + offset;
      if (x < 0 || y < 0) continue;
      final cx = x ~/ cell, cy = y ~/ cell;
      if (cx < cells && cy < cells) n += near[cy * cells + cx];
    }
    return n;
  }

  var best = (1.0, 0.0, 0.0);
  final before = score(1, 0, 0);
  var most = before;
  void search(double ds, int ns, double dp, int np) {
    final (s0, x0, y0) = best;
    for (var i = -ns; i <= ns; i++) {
      for (var j = -np; j <= np; j++) {
        for (var k = -np; k <= np; k++) {
          final at = (s0 + i * ds, x0 + j * dp, y0 + k * dp);
          final n = score(at.$1, at.$2, at.$3);
          if (n > most) {
            most = n;
            best = at;
          }
        }
      }
    }
  }

  search(0.015, 4, 3, 6);
  search(0.005, 2, 1, 2);
  // Only a clear gain is worth moving a frame for.
  if (most < before * 1.08) return;
  final (s, dx, dy) = best;
  frame.steps = [
    for (final (c, v) in frame.steps)
      (
        c,
        [
          for (final (i, n) in v.indexed)
            (n - 256) * s + 256 + (i.isEven ? dx : dy),
        ],
      ),
  ];
}

/// Points at most 2 units apart, long straight lines included.
List<Point<double>> _dense(List<PathStep> steps) {
  final out = <Point<double>>[];
  for (final c in _contours(steps)) {
    final p = _points(c);
    for (var i = 0; i + 1 < p.length; i++) {
      final n = max(1, (p[i].distanceTo(p[i + 1]) / 2).ceil());
      for (var k = 0; k < n; k++) {
        out.add(p[i] + (p[i + 1] - p[i]) * (k / n));
      }
    }
  }
  return out;
}

List<List<PathStep>> _contours(List<PathStep> steps) {
  final out = <List<PathStep>>[];
  for (final s in steps) {
    if (s.$1 == 'M' || out.isEmpty) out.add([]);
    out.last.add(s);
  }
  return out;
}

/// Dust from tracing would widen the crop.
List<PathStep> _withoutSpecks(List<PathStep> steps) {
  final contours = _contours(steps);
  final all = _bounds(_points(steps));
  final speck = max(all.width, all.height) * 0.006;
  return [
    for (final c in contours)
      if (_bounds(_points(c)) case final b
          when b.width > speck || b.height > speck)
        ...c,
  ];
}

/// Points along the path, close enough together to measure it.
List<Point<double>> _points(List<PathStep> steps) {
  final out = <Point<double>>[];
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  for (final (c, v) in steps) {
    switch (c) {
      case 'C':
        for (var i = 1; i <= 6; i++) {
          final t = i / 6, u = 1 - t;
          double at(double p, int k) =>
              u * u * u * p +
              3 * u * u * t * v[k] +
              3 * u * t * t * v[k + 2] +
              t * t * t * v[k + 4];
          out.add(Point(at(x, 0), at(y, 1)));
        }
        x = v[4];
        y = v[5];
      case 'Z':
        x = startX;
        y = startY;
        out.add(Point(x, y));
      default:
        x = v[0];
        y = v[1];
        if (c == 'M') {
          startX = x;
          startY = y;
        }
        out.add(Point(x, y));
    }
  }
  return out;
}

Rectangle<double> _bounds(List<Point<double>> points) {
  var l = double.infinity, t = double.infinity;
  var r = double.negativeInfinity, b = double.negativeInfinity;
  for (final p in points) {
    l = min(l, p.x);
    t = min(t, p.y);
    r = max(r, p.x);
    b = max(b, p.y);
  }
  return Rectangle(l, t, r - l, b - t);
}

/// How wide the lines typically are. The middle value, so that solid parts such
/// as a black bar do not count for more than their outline. Some traced lines
/// are hollow, two hairlines with a gap: they count as one line, and the gap is
/// returned as well.
(double, double) _lineWidth(
  List<PathStep> steps,
  int width,
  int height, {
  required bool evenOdd,
}) {
  final rows = List.generate(height, (_) => <(double, int)>[]);
  final outline = <(Point<double>, Point<double>)>[];
  for (final c in _contours(steps)) {
    final p = _points(c);
    for (var i = 0; i < p.length; i++) {
      final a = p[i], b = p[(i + 1) % p.length];
      final (top, bottom, turn) = a.y < b.y ? (a, b, 1) : (b, a, -1);
      if (a.distanceTo(b) > 0.5) outline.add((a, b));
      for (var y = (top.y - 0.5).ceil(); y + 0.5 < bottom.y; y++) {
        final t = (y + 0.5 - top.y) / (bottom.y - top.y);
        rows[y].add((top.x + (bottom.x - top.x) * t, turn));
      }
    }
  }
  final ink = List.filled(width * height, false);
  for (final (y, row) in rows.indexed) {
    row.sort((a, b) => a.$1.compareTo(b.$1));
    var winding = 0;
    for (var i = 0; i + 1 < row.length; i++) {
      winding += evenOdd ? 1 : row[i].$2;
      if (evenOdd ? winding.isEven : winding == 0) continue;
      ink.fillRange(
        y * width + row[i].$1.round(),
        y * width + max(row[i].$1.round(), row[i + 1].$1.round()),
        true,
      );
    }
  }

  // From the middle of each piece of outline, straight across the line.
  final widths = <double>[], gaps = <double>[];
  for (final (a, b) in outline) {
    final n = a.distanceTo(b);
    final nx = -(b.y - a.y) / n, ny = (b.x - a.x) / n;
    final mid = (a + b) * 0.5;
    bool at(double d) {
      final x = (mid.x + nx * d).floor(), y = (mid.y + ny * d).floor();
      return x >= 0 && y >= 0 && x < width && y < height && ink[y * width + x];
    }

    double run(double from, double way, bool colour, double most) {
      var d = 0.0;
      while (d < most && at(from + way * d) == colour) {
        d += 0.5;
      }
      return d;
    }

    final way = at(1.5) ? 1.0 : (at(-1.5) ? -1.0 : 0.0);
    if (way == 0) continue;
    final own = run(way * 0.5, way, true, 60) + 0.5;
    var line = own, hollow = 0.0;
    for (final (from, side) in [(way * own, way), (-way, -way)]) {
      final gap = run(from, side, false, 7);
      if (gap >= 7 || gap < 1) continue;
      final other = run(from + side * gap, side, true, 60);
      if (other >= 7) continue;
      line += gap + other;
      hollow = max(hollow, gap);
    }
    widths.add(line);
    gaps.add(hollow);
  }
  widths.sort();
  gaps.sort();
  return (widths[widths.length ~/ 2], gaps[gaps.length ~/ 2]);
}

/// Relative commands with whole numbers, as short as SVG allows.
String _pathData(List<PathStep> steps) {
  final out = StringBuffer();
  var x = 0, y = 0, startX = 0, startY = 0;
  var last = '';
  void write(String command, List<int> numbers) {
    if (command != last || command == 'm') out.write(command);
    var first = command != last || command == 'm';
    for (final n in numbers) {
      if (!first && n >= 0) out.write(' ');
      out.write(n);
      first = false;
    }
    last = command;
  }

  for (final (c, v) in steps) {
    if (c == 'Z') {
      out.write('z');
      last = 'z';
      x = startX;
      y = startY;
      continue;
    }
    final p = [for (final n in v) n.round()];
    final endX = p[p.length - 2], endY = p.last;
    final relative = [for (final (i, n) in p.indexed) n - (i.isEven ? x : y)];
    if (c == 'M') {
      write('m', relative);
      startX = endX;
      startY = endY;
    } else if (relative.every((n) => n == 0)) {
      continue;
    } else if (c == 'L' || _flat(x, y, p)) {
      write('l', [endX - x, endY - y]);
    } else {
      write('c', relative);
    }
    x = endX;
    y = endY;
  }
  return out.toString();
}

/// Whether both handles are within half a unit of the straight line.
bool _flat(int x, int y, List<int> p) {
  final dx = p[4] - x, dy = p[5] - y;
  final length = sqrt(dx * dx + dy * dy);
  if (length == 0) return false;
  for (var i = 0; i < 4; i += 2) {
    final hx = p[i] - x, hy = p[i + 1] - y;
    if ((hx * dy - hy * dx).abs() / length > 0.6) return false;
    final along = (hx * dx + hy * dy) / length;
    if (along < -1 || along > length + 1) return false;
  }
  return true;
}
