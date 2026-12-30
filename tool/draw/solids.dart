import 'dart:math';

/// A point or direction in centimetres: x to the figure's right, y to its
/// front, z up.
class V {
  const V(this.x, this.y, this.z);

  final double x, y, z;

  static const zero = V(0, 0, 0);
  static const right = V(1, 0, 0);
  static const front = V(0, 1, 0);
  static const up = V(0, 0, 1);

  V operator +(V o) => V(x + o.x, y + o.y, z + o.z);
  V operator -(V o) => V(x - o.x, y - o.y, z - o.z);
  V operator *(double k) => V(x * k, y * k, z * k);
  V operator -() => V(-x, -y, -z);

  double dot(V o) => x * o.x + y * o.y + z * o.z;
  V cross(V o) => V(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => sqrt(dot(this));
  V get unit => this * (1 / max(length, 1e-9));

  /// The part of this at right angles to [axis].
  V across(V axis) => this - axis * dot(axis);

  V lerp(V o, double t) => this + (o - this) * t;

  /// Turned around [axis], counterclockwise when it points at the viewer.
  V turned(V axis, double degrees) {
    final a = axis.unit, r = degrees * pi / 180;
    return this * cos(r) +
        a.cross(this) * sin(r) +
        a * (a.dot(this) * (1 - cos(r)));
  }

  V get mirrored => V(-x, y, z);

  @override
  String toString() =>
      '(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)}, '
      '${z.toStringAsFixed(1)})';
}

/// Something solid. Parts of one [group] melt into each other; where two groups
/// touch, the pen draws a line.
abstract class Solid {
  Solid(this.group, this.centre, this.reach, {this.melt = 1});

  final int group;

  /// A ball around the solid.
  final V centre;
  final double reach;

  /// How softly it joins the rest of its group, in centimetres.
  final double melt;

  /// A stick around the solid, a closer fit than the ball for long ones.
  (V, V, double) get stick => (centre, centre, reach);

  /// Cuts everything on the far side of a plane away.
  V? cutAt;
  V? cutTowards;

  double shape(double x, double y, double z);

  double distance(double x, double y, double z) {
    final d = shape(x, y, z);
    final at = cutAt, to = cutTowards;
    if (at == null || to == null) return d;
    final cut = (x - at.x) * to.x + (y - at.y) * to.y + (z - at.z) * to.z;
    return max(d, cut);
  }
}

/// An egg shape along [along], with a radius for each of its three axes.
class Egg extends Solid {
  Egg(
    int group,
    V centre, {
    required V along,
    required V front,
    required this.r1,
    required this.r2,
    required this.r3,
    super.melt,
  }) : u = along.unit,
       w = front.across(along.unit).unit,
       super(group, centre, max(r1, max(r2, r3))) {
    v = u.cross(w);
  }

  /// Along, sideways and to the front.
  final double r1, r2, r3;
  final V u, w;
  late final V v;

  @override
  double shape(double x, double y, double z) {
    final px = x - centre.x, py = y - centre.y, pz = z - centre.z;
    final a = (px * u.x + py * u.y + pz * u.z) / r1;
    final b = (px * v.x + py * v.y + pz * v.z) / r2;
    final c = (px * w.x + py * w.y + pz * w.z) / r3;
    final k0 = sqrt(a * a + b * b + c * c);
    if (k0 < 1e-6) return -min(r1, min(r2, r3));
    final a2 = a / r1, b2 = b / r2, c2 = c / r3;
    final k1 = sqrt(a2 * a2 + b2 * b2 + c2 * c2);
    return k0 * (k0 - 1) / k1;
  }
}

/// A rounded stick from [a] to [b] that may get thinner on the way.
class Limb extends Solid {
  Limb(int group, this.a, this.b, this.ra, this.rb, {super.melt})
    : _ba = b - a,
      super(group, a.lerp(b, 0.5), (b - a).length / 2 + max(ra, rb)) {
    _l2 = max(_ba.dot(_ba), 1e-6);
    _rr = ra - rb;
    _a2 = _l2 - _rr * _rr;
    _il2 = 1 / _l2;
  }

  final V a, b;
  final double ra, rb;
  final V _ba;

  @override
  (V, V, double) get stick => (a, b, max(ra, rb));
  late final double _l2, _rr, _a2, _il2;

  @override
  double shape(double x, double y, double z) {
    final px = x - a.x, py = y - a.y, pz = z - a.z;
    final h = px * _ba.x + py * _ba.y + pz * _ba.z;
    final k = h - _l2;
    final qx = px * _l2 - _ba.x * h;
    final qy = py * _l2 - _ba.y * h;
    final qz = pz * _l2 - _ba.z * h;
    final x2 = qx * qx + qy * qy + qz * qz;
    final y2 = h * h * _l2, z2 = k * k * _l2;
    final s = _rr.sign * _rr * _rr * x2;
    if (k.sign * _a2 * z2 > s) return sqrt(x2 + z2) * _il2 - rb;
    if (h.sign * _a2 * y2 < s) return sqrt(x2 + y2) * _il2 - ra;
    return (sqrt(x2 * _a2 * _il2) + h * _rr) * _il2 - ra;
  }
}

/// A flat-ended cylinder, such as a bar or a weight plate.
class Rod extends Solid {
  Rod(int group, this.a, this.b, this.radius, {this.edge = 0.3})
    : _axis = (b - a).unit,
      _half = (b - a).length / 2,
      super(
        group,
        a.lerp(b, 0.5),
        sqrt(pow((b - a).length / 2, 2) + radius * radius),
        melt: 0,
      );

  final V a, b;
  final double radius, edge;

  @override
  (V, V, double) get stick => (a, b, radius);
  final V _axis;
  final double _half;

  @override
  double shape(double x, double y, double z) {
    final px = x - centre.x, py = y - centre.y, pz = z - centre.z;
    final h = px * _axis.x + py * _axis.y + pz * _axis.z;
    final r = sqrt(max(0, px * px + py * py + pz * pz - h * h));
    final dr = r - radius + edge, dh = h.abs() - _half + edge;
    return min(max(dr, dh), 0) +
        sqrt(pow(max(dr, 0), 2) + pow(max(dh, 0), 2)) -
        edge;
  }
}

/// A box with [size] along [ax], [ay] and the direction across both.
class Block extends Solid {
  Block(
    int group,
    V centre,
    this.size, {
    V ax = V.right,
    V ay = V.front,
    this.edge = 0.4,
  }) : u = ax.unit,
       v = ay.across(ax.unit).unit,
       super(group, centre, size.length / 2, melt: 0) {
    w = u.cross(v);
  }

  final V size, u, v;
  late final V w;
  final double edge;

  @override
  (V, V, double) get stick {
    final (axis, length, a, b) = [
      (u, size.x, size.y, size.z),
      (v, size.y, size.x, size.z),
      (w, size.z, size.x, size.y),
    ].reduce((m, e) => e.$2 > m.$2 ? e : m);
    final half = axis * (length / 2);
    return (centre - half, centre + half, sqrt(a * a + b * b) / 2);
  }

  @override
  double shape(double x, double y, double z) {
    final px = x - centre.x, py = y - centre.y, pz = z - centre.z;
    final a = (px * u.x + py * u.y + pz * u.z).abs() - size.x / 2 + edge;
    final b = (px * v.x + py * v.y + pz * v.z).abs() - size.y / 2 + edge;
    final c = (px * w.x + py * w.y + pz * w.z).abs() - size.z / 2 + edge;
    final ma = max(a, 0.0), mb = max(b, 0.0), mc = max(c, 0.0);
    return sqrt(ma * ma + mb * mb + mc * mc) + min(max(a, max(b, c)), 0) - edge;
  }
}

/// A ring around [axis], such as the handle of a kettlebell.
class Ring extends Solid {
  Ring(int group, V centre, V axis, this.radius, this.thickness)
    : _axis = axis.unit,
      super(group, centre, radius + thickness, melt: 0);

  final V _axis;
  final double radius, thickness;

  @override
  double shape(double x, double y, double z) {
    final px = x - centre.x, py = y - centre.y, pz = z - centre.z;
    final h = px * _axis.x + py * _axis.y + pz * _axis.z;
    final r = sqrt(max(0, px * px + py * py + pz * pz - h * h)) - radius;
    return sqrt(r * r + h * h) - thickness;
  }
}

/// A line in space: a cable, a band or a rail.
class Wire {
  const Wire(this.points, {this.weight = 1, this.tapers = false});

  final List<V> points;

  /// Compared with an ordinary line.
  final double weight;

  /// Thin at both ends, like a short stroke of the pen.
  final bool tapers;
}

/// Everything in one frame.
class Scene {
  final solids = <Solid>[];
  final wires = <Wire>[];

  /// A pen stroke on the surface of [group]. Each point is looked up from
  /// inside the body: a place and the direction out of it.
  void stroke(int group, List<(V, V)> points, {double weight = 0.8}) {
    final parts = [
      for (final s in solids)
        if (s.group == group) s,
    ];
    final on = <V>[];
    for (final (from, out) in points) {
      final o = out.unit;
      var at = 32.0;
      for (var i = 0; i < 60; i++) {
        final p = from + o * at;
        var d = double.infinity;
        for (final s in parts) {
          d = min(d, s.distance(p.x, p.y, p.z));
        }
        if (d < 0.03) break;
        at -= d;
        if (at < 0) return;
      }
      on.add(from + o * (at + 0.25));
    }
    // Rounded through the points.
    final smooth = <V>[];
    for (var i = 0; i + 1 < on.length; i++) {
      final a = on[max(0, i - 1)], b = on[i];
      final c = on[i + 1], d = on[min(on.length - 1, i + 2)];
      for (var k = 0; k < 6; k++) {
        final t = k / 6, t2 = t * t, t3 = t2 * t;
        smooth.add(
          (b * 2 +
                  (c - a) * t +
                  (a * 2 - b * 5 + c * 4 - d) * t2 +
                  (b * 3 - a - c * 3 + d) * t3) *
              0.5,
        );
      }
    }
    smooth.add(on.last);
    wires.add(Wire(smooth, weight: weight, tapers: true));
  }
}
