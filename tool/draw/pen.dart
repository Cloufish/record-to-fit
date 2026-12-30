import 'dart:math';
import 'dart:typed_data';

import 'body.dart' show Part;
import 'solids.dart';

/// Where the viewer stands: degrees around the figure, 0 in front of it and 90
/// at its right hand, and degrees above the ground.
class Eye {
  Eye(double around, [double above = 12])
    : towards = V(
        sin(around * pi / 180) * cos(above * pi / 180),
        cos(around * pi / 180) * cos(above * pi / 180),
        sin(above * pi / 180),
      ) {
    right = V.up.cross(towards).unit;
    up = towards.cross(right);
  }

  /// From the figure to the viewer.
  final V towards;
  late final V right, up;
}

/// The area of the picture that is drawn, in centimetres on the paper.
class Paper {
  const Paper(this.left, this.top, this.width, this.height);

  final double left, top, width, height;

  Paper expandedTo(Paper o) {
    final l = min(left, o.left), t = max(top, o.top);
    return Paper(
      l,
      t,
      max(left + width, o.left + o.width) - l,
      t - min(top - height, o.top - o.height),
    );
  }
}

/// The longest side and the pen, in the units of the drawing files.
const size = 1000.0;
const _margin = 8.0;
const _pen = 8.0;

/// How far apart two groups are kept, so blending never crosses them.
const _far = 1e9;

class _View {
  _View(this.scene, this.eye, this.paper, this.scale)
    : w = (paper.width * scale).ceil() + 1,
      h = (paper.height * scale).ceil() + 1 {
    depth = Float32List(w * h)..fillRange(0, w * h, _far);
    normal = Float32List(w * h * 3);
    group = Uint8List(w * h);
    _look();
  }

  final Scene scene;
  final Eye eye;
  final Paper paper;

  /// Pixels per centimetre.
  final double scale;
  final int w, h;
  late final Float32List depth, normal;
  late final Uint8List group;

  static const _tile = 16;

  late final _ordered = [...scene.solids]
    ..sort((a, b) => a.group.compareTo(b.group));

  void _look() {
    final e = eye;
    double px(V p) => (p.dot(e.right) - paper.left) * scale;
    double py(V p) => (paper.top - p.dot(e.up)) * scale;
    final sticks = [
      for (final s in _ordered)
        if (s.stick case (final a, final b, final r))
          (
            Point(px(a), py(a)),
            Point(px(b), py(b)),
            max(a.dot(e.towards), b.dot(e.towards)) + r + 1.5,
            min(a.dot(e.towards), b.dot(e.towards)) - r - 1.5,
            (r + 1.5) * scale + _tile * 0.71,
          ),
    ];
    for (var ty = 0; ty < h; ty += _tile) {
      for (var tx = 0; tx < w; tx += _tile) {
        final near = <Solid>[];
        var front = -_far, back = _far;
        final mid = Point(tx + _tile / 2, ty + _tile / 2);
        for (final (i, (a, b, most, least, r)) in sticks.indexed) {
          final ab = b - a, am = mid - a;
          final l2 = ab.x * ab.x + ab.y * ab.y;
          final t = l2 == 0
              ? 0.0
              : ((am.x * ab.x + am.y * ab.y) / l2).clamp(0.0, 1.0);
          if ((a + ab * t).squaredDistanceTo(mid) > r * r) continue;
          near.add(_ordered[i]);
          front = max(front, most);
          back = min(back, least);
        }
        if (near.isEmpty) continue;
        for (var y = ty; y < min(h, ty + _tile); y++) {
          for (var x = tx; x < min(w, tx + _tile); x++) {
            _march(near, x, y, front, back);
          }
        }
      }
    }
  }

  int _hitGroup = 0;

  double _distance(List<Solid> near, double x, double y, double z) {
    var best = _far, bestGroup = 0;
    var i = 0;
    while (i < near.length) {
      final g = near[i].group;
      var d = _far;
      for (; i < near.length && near[i].group == g; i++) {
        final s = near[i];
        final n = s.distance(x, y, z);
        final k = s.melt;
        if (k > 0 && d < _far) {
          final gap = k - (d - n).abs();
          d = min(d, n) - (gap > 0 ? gap * gap / (4 * k) : 0);
        } else {
          d = min(d, n);
        }
      }
      if (d < best) {
        best = d;
        bestGroup = g;
      }
    }
    _hitGroup = bestGroup;
    return best;
  }

  void _march(List<Solid> near, int px, int py, double front, double back) {
    final e = eye;
    final sx = paper.left + px / scale, sy = paper.top - py / scale;
    final ox = e.right.x * sx + e.up.x * sy;
    final oy = e.right.y * sx + e.up.y * sy;
    final oz = e.right.z * sx + e.up.z * sy;
    final t = e.towards;
    var at = front;
    for (var step = 0; step < 90 && at > back; step++) {
      final x = ox + t.x * at, y = oy + t.y * at, z = oz + t.z * at;
      final d = _distance(near, x, y, z);
      if (d < 0.03) {
        final i = py * w + px;
        depth[i] = at;
        group[i] = _hitGroup;
        const n = 0.08;
        final a = _distance(near, x + n, y - n, z - n);
        final b = _distance(near, x - n, y - n, z + n);
        final c = _distance(near, x - n, y + n, z - n);
        final f = _distance(near, x + n, y + n, z + n);
        final nx = a - b - c + f, ny = -a - b + c + f, nz = -a + b - c + f;
        final l = max(sqrt(nx * nx + ny * ny + nz * nz), 1e-9);
        normal[i * 3] = nx / l;
        normal[i * 3 + 1] = ny / l;
        normal[i * 3 + 2] = nz / l;
        return;
      }
      at -= d * 0.92;
    }
  }
}

/// The part of the paper [scene] covers, null when it is empty.
Paper? extent(Scene scene, Eye eye) {
  var l = _far, r = -_far, t = -_far, b = _far;
  void add(double x, double y) {
    l = min(l, x);
    r = max(r, x);
    t = max(t, y);
    b = min(b, y);
  }

  for (final s in scene.solids) {
    final x = s.centre.dot(eye.right), y = s.centre.dot(eye.up);
    add(x - s.reach, y - s.reach);
    add(x + s.reach, y + s.reach);
  }
  final rough = _View(scene, eye, Paper(l, t, r - l, t - b), 1);
  l = _far;
  r = -_far;
  final (left, top) = (rough.paper.left, rough.paper.top);
  t = -_far;
  b = _far;
  for (var y = 0; y < rough.h; y++) {
    for (var x = 0; x < rough.w; x++) {
      if (rough.group[y * rough.w + x] == 0) continue;
      add(left + x - 0.6, top - y + 0.6);
      add(left + x + 0.6, top - y - 0.6);
    }
  }
  for (final w in scene.wires) {
    for (final p in w.points) {
      add(p.dot(eye.right), p.dot(eye.up));
    }
  }
  return l > r ? null : Paper(l, t, r - l, t - b);
}

/// Draws the outlines of [scene] on [paper] as a drawing file.
String draw(Scene scene, Eye eye, Paper paper, String credit) {
  final unit = (size - 2 * _margin) / max(paper.width, paper.height);
  final view = _View(
    scene,
    eye,
    Paper(
      paper.left - _margin / unit,
      paper.top + _margin / unit,
      paper.width + 2 * _margin / unit,
      paper.height + 2 * _margin / unit,
    ),
    unit,
  );
  final field = _ink(view);
  return '<svg xmlns="http://www.w3.org/2000/svg" '
      'viewBox="0 0 ${view.w - 1} ${view.h - 1}"><!-- $credit -->'
      '<path fill="#111" fill-rule="evenodd" '
      'd="${_trace(field, view.w, view.h)}"/></svg>\n';
}

double _ramp(double from, double to, double v) {
  final t = ((v - from) / (to - from)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// For every pixel how deep it is inside a line, in units; negative outside.
Float32List _ink(_View v) {
  const reach = 7;
  final field = Float32List(v.w * v.h)..fillRange(0, v.w * v.h, -3);
  void dot(double x, double y, double radius) {
    if (radius <= 0.3) return;
    final x0 = max(0, (x - reach).ceil()),
        x1 = min(v.w - 1, (x + reach).floor());
    final y0 = max(0, (y - reach).ceil()),
        y1 = min(v.h - 1, (y + reach).floor());
    for (var j = y0; j <= y1; j++) {
      for (var i = x0; i <= x1; i++) {
        final d = radius - sqrt((i - x) * (i - x) + (j - y) * (j - y));
        final at = j * v.w + i;
        if (d > field[at]) field[at] = d;
      }
    }
  }

  final e = v.eye;
  double facing(int i) =>
      v.normal[i * 3] * e.towards.x +
      v.normal[i * 3 + 1] * e.towards.y +
      v.normal[i * 3 + 2] * e.towards.z;
  double sideways(int i, V d) =>
      v.normal[i * 3] * d.x +
      v.normal[i * 3 + 1] * d.y +
      v.normal[i * 3 + 2] * d.z;

  // The step in depth from one pixel to the next that its slope explains.
  double jump(int a, int b, V d) {
    if (v.group[a] == 0 && v.group[b] == 0) return 0;
    if (v.group[a] == 0 || v.group[b] == 0) return _far;
    double slope(int i) =>
        (-sideways(i, d) / max(facing(i), 0.12)).clamp(-6.0, 6.0) / v.scale;
    final step = v.depth[b] - v.depth[a];
    return min((step - slope(a)).abs(), (step - slope(b)).abs());
  }

  for (var y = 0; y < v.h - 1; y++) {
    for (var x = 0; x < v.w - 1; x++) {
      final i = y * v.w + x;
      for (final (n, dx, dy, d) in [
        (i + 1, 0.5, 0.0, e.right),
        (i + v.w, 0.0, 0.5, -e.up),
      ]) {
        final gap = jump(i, n, d);
        if (gap <= 0.25) continue;
        final outline = gap >= _far;
        dot(
          x + dx,
          y + dy,
          outline ? _pen * 0.5 : _pen * (0.18 + 0.3 * _ramp(0.25, 1.4, gap)),
        );
      }
    }
  }

  // Valleys between muscles, and the edges of equipment.
  final crease = Float32List(v.w * v.h);
  const far = 3;
  for (var y = far; y < v.h - far; y++) {
    for (var x = far; x < v.w - far; x++) {
      final i = y * v.w + x;
      if (v.group[i] == 0) continue;
      final gear = v.group[i] >= Part.gear;
      var most = 0.0;
      for (final (o, d) in [(far, e.right), (far * v.w, -e.up)]) {
        final a = i - o, b = i + o;
        if (v.group[a] == 0 || v.group[b] == 0) continue;
        final dot3 =
            v.normal[a * 3] * v.normal[b * 3] +
            v.normal[a * 3 + 1] * v.normal[b * 3 + 1] +
            v.normal[a * 3 + 2] * v.normal[b * 3 + 2];
        final turn = acos(dot3.clamp(-1.0, 1.0)) * 180 / pi;
        // A valley: the two sides lean towards each other.
        final valley = sideways(a, d) > sideways(b, d);
        if (!valley && !gear) continue;
        // The edge of a round shape turns quickly too; that is no line.
        if (min(facing(a), facing(b)) < 0.18) continue;
        most = max(most, turn);
      }
      crease[i] = most;
    }
  }
  for (var y = far; y < v.h - far; y++) {
    for (var x = far; x < v.w - far; x++) {
      final i = y * v.w + x;
      final c = crease[i];
      if (c < 26) continue;
      // Only the middle of the valley.
      if ((crease[i - 1] > c || crease[i + 1] >= c) &&
          (crease[i - v.w] > c || crease[i + v.w] >= c)) {
        continue;
      }
      dot(x.toDouble(), y.toDouble(), _pen * 0.44 * _ramp(20, 62, c));
    }
  }

  for (final w in v.scene.wires) {
    for (var k = 0; k + 1 < w.points.length; k++) {
      final a = w.points[k], b = w.points[k + 1];
      final n = max(1, ((b - a).length * v.scale * 0.7).ceil());
      for (var j = 0; j <= n; j++) {
        final along = (k + j / n) / (w.points.length - 1);
        final width = w.tapers ? sqrt(sin(pi * along.clamp(0.02, 0.98))) : 1;
        final p = a.lerp(b, j / n);
        final x = (p.dot(e.right) - v.paper.left) * v.scale;
        final y = (v.paper.top - p.dot(e.up)) * v.scale;
        final cx = x.round(), cy = y.round();
        if (cx < 0 || cy < 0 || cx >= v.w || cy >= v.h) continue;
        final i = cy * v.w + cx;
        final hidden = v.group[i] != 0 && v.depth[i] > p.dot(e.towards) + 0.6;
        if (!hidden) dot(x, y, _pen * 0.42 * w.weight * width);
      }
    }
  }
  return _soften(field, v.w, v.h);
}

/// Takes the small steps between pixels out of the lines.
Float32List _soften(Float32List f, int w, int h) {
  var from = f;
  for (var round = 0; round < 2; round++) {
    final to = Float32List(w * h)..fillRange(0, w * h, -3);
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        to[i] =
            (from[i] * 4 +
                (from[i - 1] + from[i + 1] + from[i - w] + from[i + w]) * 2 +
                from[i - w - 1] +
                from[i - w + 1] +
                from[i + w - 1] +
                from[i + w + 1]) /
            16;
      }
    }
    from = to;
  }
  return from;
}

/// The outline of everything above zero, as short relative path commands.
String _trace(Float32List f, int w, int h) {
  // Marching squares: every crossed cell edge knows the next one.
  final next = <int, int>{};
  int across(int x, int y) => (y * w + x) * 2;
  int down(int x, int y) => (y * w + x) * 2 + 1;
  for (var y = 0; y < h - 1; y++) {
    for (var x = 0; x < w - 1; x++) {
      final a = f[y * w + x] > 0, b = f[y * w + x + 1] > 0;
      final c = f[(y + 1) * w + x + 1] > 0, d = f[(y + 1) * w + x] > 0;
      final code = (a ? 8 : 0) | (b ? 4 : 0) | (c ? 2 : 0) | (d ? 1 : 0);
      if (code == 0 || code == 15) continue;
      final n = across(x, y), s = across(x, y + 1);
      final l = down(x, y), r = down(x + 1, y);
      // Ink on the left of the way walked.
      switch (code) {
        case 1:
          next[l] = s;
        case 2:
          next[s] = r;
        case 3:
          next[l] = r;
        case 4:
          next[r] = n;
        case 5:
          next[l] = n;
          next[r] = s;
        case 6:
          next[s] = n;
        case 7:
          next[l] = n;
        case 8:
          next[n] = l;
        case 9:
          next[n] = s;
        case 10:
          next[n] = r;
          next[s] = l;
        case 11:
          next[n] = r;
        case 12:
          next[r] = l;
        case 13:
          next[r] = s;
        case 14:
          next[s] = l;
      }
    }
  }
  Point<double> place(int edge) {
    final i = edge ~/ 2, x = i % w, y = i ~/ w;
    final j = edge.isEven ? i + 1 : i + w;
    final t = f[i] / (f[i] - f[j]);
    return edge.isEven
        ? Point(x + t, y.toDouble())
        : Point(x.toDouble(), y + t);
  }

  final out = StringBuffer();
  var px = 0, py = 0;
  void go(String command, Point<int> p) {
    final dx = p.x - px, dy = p.y - py;
    out.write('$command$dx${dy < 0 ? '' : ' '}$dy');
    px = p.x;
    py = p.y;
  }

  while (next.isNotEmpty) {
    final start = next.keys.first;
    final loop = <Point<double>>[];
    int? at = start;
    while (at != null && next.containsKey(at)) {
      loop.add(place(at));
      at = next.remove(at);
    }
    var area = 0.0;
    for (var i = 0; i < loop.length; i++) {
      final a = loop[i], b = loop[(i + 1) % loop.length];
      area += (a.x * b.y - b.x * a.y) / 2;
    }
    if (area.abs() < 14) continue;
    final kept = _simplify(loop);
    if (kept.length < 3) continue;
    final first = kept.first;
    go('m', first);
    var last = first;
    var command = 'l';
    for (final p in kept.skip(1)) {
      if (p == last) continue;
      go(command == 'l' ? 'l' : (p.x - px < 0 ? '' : ' '), p);
      command = '';
      last = p;
    }
    out.write('z');
    // Closing goes back to the start.
    px = first.x;
    py = first.y;
  }
  return out.toString();
}

/// Leaves out points the line passes within a third of a unit anyway.
List<Point<int>> _simplify(List<Point<double>> loop) {
  if (loop.length < 8) {
    return [for (final p in loop) Point(p.x.round(), p.y.round())];
  }
  final keep = List.filled(loop.length + 1, false);
  final points = [...loop, loop.first];
  final half = loop.length ~/ 2;
  keep[0] = keep[half] = keep[loop.length] = true;
  void split(int a, int b) {
    if (b - a < 2) return;
    final p = points[a], q = points[b];
    final dx = q.x - p.x, dy = q.y - p.y, l = sqrt(dx * dx + dy * dy);
    var worst = 0.0, at = a;
    for (var i = a + 1; i < b; i++) {
      final o = points[i];
      final d = l < 1e-6
          ? o.distanceTo(p)
          : ((o.x - p.x) * dy - (o.y - p.y) * dx).abs() / l;
      if (d > worst) {
        worst = d;
        at = i;
      }
    }
    if (worst < 0.35) return;
    keep[at] = true;
    split(a, at);
    split(at, b);
  }

  split(0, half);
  split(half, loop.length);
  return [
    for (var i = 0; i < loop.length; i++)
      if (keep[i]) Point(points[i].x.round(), points[i].y.round()),
  ];
}
