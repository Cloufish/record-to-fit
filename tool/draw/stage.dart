import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'solids.dart';

/// One exercise: where to look from, and what the scene is at [Stage.t], which
/// runs from 0 at the start of the movement to 1 at its end.
class Picture {
  Picture(this.eye, this.build, {this.frames = 3});

  final Eye eye;
  final void Function(Stage s) build;

  /// 1 for a position that is held.
  final int frames;

  List<Stage> stages() => [
    for (var i = 0; i < frames; i++)
      Stage(frames == 1 ? 0 : i / (frames - 1)).._play(build),
  ];
}

/// A scene with the furniture of a gym, and shorthand for posing in it.
class Stage extends Scene {
  Stage(this.t);

  final double t;
  final problems = <String>[];
  var _group = Part.gear;

  void _play(void Function(Stage) build) => build(this);

  int get _next => ++_group;

  double mix(double a, double b) => a + (b - a) * t;
  V move(V a, V b) => a.lerp(b, t);

  /// One value for each of the three frames.
  T pick<T>(T a, T b, T c) => t < 0.25 ? a : (t < 0.75 ? b : c);

  Figure man(Pose p) => _figure(Figure(p));

  /// Someone who helps the [man].
  Figure partner(Pose p) => _figure(Figure(p, partner: true));

  Figure _figure(Figure f) {
    f.addTo(this);
    problems.addAll(f.problems);
    return f;
  }

  // ---- Weights

  void barbell(
    V at, {
    V dir = V.right,
    double half = 74,
    double plate = 17,
    int plates = 1,
    bool ez = false,
  }) {
    final d = dir.unit, g = _next;
    if (ez) {
      // The bends of the bar, up and down along the grip.
      final up = V.up.across(d).unit;
      final p = [
        for (final (x, z) in [
          (-half, 0.0), (-24.0, 0.0), (-17.0, 2.5), (-9.0, -1.5), (0.0, 1.0), //
          (9.0, -1.5), (17.0, 2.5), (24.0, 0.0), (half, 0.0),
        ])
          at + d * x + up * z,
      ];
      for (var i = 0; i + 1 < p.length; i++) {
        solids.add(Limb(g, p[i], p[i + 1], 1.7, 1.7, melt: 0.5));
      }
    } else {
      solids.add(Rod(g, at - d * half, at + d * half, 1.7));
    }
    for (final m in [1.0, -1.0]) {
      final o = d * m;
      if (plate == 0) continue;
      for (var i = 0; i < plates; i++) {
        final x = half - 13 + i * 4.5;
        solids.add(
          Rod(_next, at + o * x, at + o * (x + 3.6), plate - i * 3, edge: 0.8),
        );
      }
      solids.add(Rod(g, at + o * (half - 15), at + o * half, 2.3));
    }
  }

  void dumbbell(V at, V dir, {double r = 7.5}) {
    final d = dir.unit, g = _next;
    solids.add(Rod(g, at - d * 8, at + d * 8, 1.5));
    for (final m in [1.0, -1.0]) {
      solids.add(Rod(g, at + d * (6.5 * m), at + d * (13 * m), r, edge: 1));
    }
  }

  /// One dumbbell in each fist of [p], along what the fist holds.
  void dumbbells(Figure p) {
    dumbbell(p.rightFist, p.right.bar);
    dumbbell(p.leftFist, p.left.bar);
  }

  /// One kettlebell hanging from each fist, or towards [down].
  void kettlebells(Figure p, {V? down, V? leftDown}) {
    final d = down ?? -V.up;
    kettlebell(p.rightFist, down: d, bar: p.right.bar);
    kettlebell(p.leftFist, down: leftDown ?? d.mirrored, bar: p.left.bar);
  }

  void kettlebell(V grip, {V down = const V(0, 0, -1), V bar = V.right}) {
    final d = down.unit, b = bar.across(d).unit, g = _next;
    final corner = grip + d * 1;
    for (final m in [1.0, -1.0]) {
      solids.add(
        Limb(
          g,
          grip + b * (4 * m),
          corner + d * 8 + b * (6.5 * m),
          1.5,
          1.8,
          melt: 1,
        ),
      );
    }
    solids
      ..add(Limb(g, grip - b * 4, grip + b * 4, 1.5, 1.5, melt: 1))
      ..add(
        Egg(
          g,
          grip + d * 17.5,
          along: d,
          front: b,
          r1: 10,
          r2: 10.5,
          r3: 10.5,
          melt: 1,
        ),
      );
  }

  void disc(V at, V axis, {double r = 17, double thick = 4}) {
    final a = axis.unit;
    solids
      ..add(
        Rod(_next, at - a * (thick / 2), at + a * (thick / 2), r, edge: 0.8),
      )
      ..add(
        Rod(_next, at - a * (thick / 2 + 0.7), at + a * (thick / 2 + 0.7), 3.2),
      );
  }

  /// A traffic cone.
  void cone(V at, {double height = 32}) {
    final g = _next;
    solids
      ..add(
        Limb(g, at, at + V.up * height, 11, 1.8, melt: 0.5)
          ..cutAt = at + V.up * 3
          ..cutTowards = -V.up,
      )
      ..add(Block(_next, at + V.up * 1.5, const V(28, 28, 3), edge: 1));
  }

  void ball(V at, double r) => solids.add(
    Egg(_next, at, along: V.up, front: V.front, r1: r, r2: r, r3: r),
  );

  // ---- Furniture

  void box(V at, V size, {V ax = V.right, V ay = V.front, double edge = 0.6}) =>
      solids.add(Block(_next, at, size, ax: ax, ay: ay, edge: edge));

  void rod(V a, V b, [double r = 1.6]) => solids.add(Rod(_next, a, b, r));

  void post(V a, V b, [double thick = 5]) {
    final d = b - a;
    solids.add(
      Block(
        _next,
        a.lerp(b, 0.5),
        V(d.length, thick, thick),
        ax: d,
        ay: d.unit.dot(V.up).abs() > 0.9 ? V.front : V.up,
      ),
    );
  }

  /// A flat bench whose top is at [top]; [along] is its long side.
  void bench(
    V top, {
    V along = V.front,
    double length = 116,
    double width = 27,
  }) {
    final a = along.unit, across = a.cross(V.up).unit;
    box(top - V.up * 4, V(length, width, 8), ax: a, ay: across, edge: 2);
    for (final m in [1.0, -1.0]) {
      final foot = top + a * (length * 0.36 * m);
      post(foot - V.up * 8, V(foot.x, foot.y, 5));
      post(
        V(foot.x, foot.y, 2.5) - across * 20,
        V(foot.x, foot.y, 2.5) + across * 20,
      );
    }
  }

  /// A pad on a post: from [a] to [b], [normal] is the side it is used on.
  void pad(V a, V b, V normal, {double width = 27, double thick = 7}) {
    final d = b - a;
    final n = normal.across(d.unit).unit;
    solids.add(
      Block(
        _next,
        a.lerp(b, 0.5) - n * (thick / 2),
        V(d.length, width, thick),
        ax: d,
        ay: d.cross(n),
        edge: 2,
      ),
    );
  }

  /// A bench with its back at [degrees]. The sitter faces [facing]; [seat] is
  /// where the seat meets the back.
  void incline(V seat, double degrees, {V facing = V.front, double back = 82}) {
    final f = facing.unit;
    final r = degrees * pi / 180;
    final up = f * -cos(r) + V.up * sin(r);
    final n = f * sin(r) + V.up * cos(r);
    pad(seat + up * 2, seat + up * back, n);
    pad(seat + f * 1, seat + f * 34 + V.up * 4, V.up);
    final low = V(seat.x, seat.y, 3);
    final across = f.cross(V.up).unit;
    post(low - f * 58, low + f * 34);
    post(low + f * 16 + V.up * 3, seat + f * 16 - V.up * 6);
    post(low - f * 40 + V.up * 3, seat + up * (back * 0.62) - n * 8, 4);
    post(low + f * 34 - across * 20, low + f * 34 + across * 20);
    post(low - f * 58 - across * 20, low - f * 58 + across * 20);
  }

  void cable(V a, V b) => wires.add(Wire([a, b]));

  void band(List<V> points) => wires.add(Wire(points, weight: 1.35));

  /// A cable machine that stands at [foot] and faces [facing]. Returns where
  /// the cable leaves it, [pulley] centimetres high.
  V tower(V foot, V facing, {double pulley = 190, double height = 205}) {
    final f = facing.unit, across = f.cross(V.up).unit;
    // A column on a foot, the plates of its weight stack at the bottom.
    void part(double from, double to, V size) => box(
      foot + V.up * ((from + to) / 2),
      V(size.x, size.y, to - from),
      ax: across,
      ay: f,
    );
    part(0, 6, const V(46, 34, 0));
    for (var i = 0; i < 5; i++) {
      part(6.0 + i * 11, 17.0 + i * 11, const V(26, 15, 0));
    }
    part(61, height, const V(26, 15, 0));
    final out = foot + f * 11 + V.up * pulley;
    solids.add(Rod(_next, out - across * 1.5, out + across * 1.5, 5));
    return out + f * 4;
  }

  /// A handle in a fist, on a strap from [to].
  void strap(V grip, V to, {V bar = V.right}) {
    rod(grip - bar * 6, grip + bar * 6, 1.5);
    band([grip, to]);
  }

  /// A ring in a fist, on a strap from the ceiling.
  void ring(V grip, V to) {
    final d = (to - grip).unit;
    solids.add(Ring(_next, grip + d * 9, V.front.across(d).unit, 9, 1.4));
    band([grip + d * 18, to]);
  }

  /// A bench that slopes down to the head, with rollers for the feet. Returns
  /// the pose's up and front.
  (V, V) decline() {
    pad(const V(0, 6, 54), const V(0, -92, 26), const V(0, -0.27, 1));
    post(const V(0, 0, 3), const V(0, 0, 46));
    post(const V(0, -76, 3), const V(0, -76, 24));
    post(const V(0, -80, 3), const V(0, 40, 3));
    rod(const V(-22, 38, 44), const V(22, 38, 44), 4.5);
    post(const V(0, 38, 3), const V(0, 38, 42));
    return (const V(0, -1, -0.29).unit, const V(0, -0.29, 1).unit);
  }

  /// A high bar on two posts.
  void highBar(double z, {double y = 0, double half = 60, bool posts = true}) {
    rod(V(-half, y, z), V(half, y, z), 1.6);
    if (!posts) return;
    for (final m in [1.0, -1.0]) {
      post(V(half * m, y, 0), V(half * m, y, z + 4));
      post(V(half * m, y - 24, 2.5), V(half * m, y + 24, 2.5));
    }
  }

  /// Two low bars for the hands, over [y].
  void parallettes({double y = 4}) {
    for (final m in [1.0, -1.0]) {
      rod(V(25 * m, y - 21, 25), V(25 * m, y + 21, 25), 1.9);
      for (final k in [-17.0, 17.0]) {
        rod(V(25 * m, y + k, 3), V(25 * m, y + k, 25), 1.7);
        rod(V(25 * m - 13, y + k, 2), V(25 * m + 13, y + k, 2), 1.9);
      }
    }
  }

  /// The rails of a Smith machine and its bar at [bar].
  void smith(V bar, {double height = 212, double plate = 17}) {
    for (final m in [1.0, -1.0]) {
      final p = V(52 * m, bar.y - 6, 0);
      post(p, p + V.up * height, 7);
      post(p - V.front * 34 + V.up * 3, p + V.front * 36 + V.up * 3, 6);
    }
    post(V(-55, bar.y - 6, height), V(55, bar.y - 6, height), 7);
    barbell(bar, half: 76, plate: plate);
  }
}

/// [p] turned [degrees] to the left and then moved [by]. Places for the hands
/// in the room stay where they are.
Pose placed(Pose p, double degrees, [V by = V.zero]) {
  V turn(V v) => v.turned(V.up, degrees);
  Leg leg(Leg l) =>
      Leg(turn(l.ankle) + by, knee: turn(l.knee), toes: turn(l.toes));
  return Pose(
    hips: turn(p.hips) + by,
    up: turn(p.up),
    front: turn(p.front),
    bend: p.bend,
    twist: p.twist,
    side: p.side,
    nod: p.nod,
    ear: p.ear,
    shrug: p.shrug,
    reach: p.reach,
    right: p.right,
    left: p.left,
    rightLeg: leg(p.rightLeg),
    leftLeg: leg(p.leftLeg),
  );
}

/// A direction that leans [degrees] from straight up towards the front.
V lean(double degrees) =>
    V(0, sin(degrees * pi / 180), cos(degrees * pi / 180));

/// Standing: hips [down] and [back] from upright, the body leaning forward.
Pose stand(
  Arm right, {
  Arm? left,
  double down = 0.6,
  double back = 0,
  double forward = 0,
  double bend = 0,
  double twist = 0,
  double side = 0,
  double nod = 0,
  double ear = 0,
  double shrug = 0,
  double feet = 13,
  double toes = 0.35,
  double heels = 0,
  double floor = 0,
  Leg? rightLeg,
  Leg? leftLeg,
}) => Pose(
  hips: V(0, -back, hipHeight - down + heels + floor),
  up: lean(forward),
  front: lean(forward + 90),
  bend: bend,
  twist: twist,
  side: side,
  nod: nod,
  ear: ear,
  shrug: shrug,
  right: right,
  left: left,
  rightLeg:
      rightLeg ??
      Leg(
        V(feet, heels * -0.2, ankleHeight + heels + floor),
        toes: V(toes, 1, -heels * 0.085),
        knee: V(toes, 1, 0),
      ),
  leftLeg: leftLeg,
);

/// Sitting on something [seat] high, feet on the floor.
Pose sit(
  Arm right, {
  Arm? left,
  double seat = 45,
  double forward = 0,
  double bend = 0,
  double twist = 0,
  double side = 0,
  double nod = 0,
  double feet = 17,
  double reach = 40,
  Leg? rightLeg,
  Leg? leftLeg,
}) => Pose(
  hips: V(0, 0, seat + 10),
  up: lean(forward),
  front: lean(forward + 90),
  bend: bend,
  twist: twist,
  side: side,
  nod: nod,
  right: right,
  left: left,
  rightLeg:
      rightLeg ??
      Leg(
        V(feet, reach, ankleHeight),
        toes: const V(0.3, 1, 0),
        knee: const V(0.2, 0.6, 1),
      ),
  leftLeg: leftLeg,
);

/// On the back at height [on], the head at the far end and the feet towards
/// the front. [raise] tips the upper body up.
Pose supine(
  Arm right, {
  Arm? left,
  double on = 0,
  double raise = 0,
  double hips = 0,
  double bend = 0,
  double twist = 0,
  double nod = 8,
  required Leg rightLeg,
  Leg? leftLeg,
}) => Pose(
  hips: V(0, 0, on + 10.5 + hips),
  up: lean(raise - 90),
  front: lean(raise),
  bend: bend,
  twist: twist,
  nod: nod,
  right: right,
  left: left,
  rightLeg: rightLeg,
  leftLeg: leftLeg,
);

/// Sitting on the floor.
Pose floorSit(
  Arm right, {
  Arm? left,
  double forward = 0,
  double bend = 0,
  double twist = 0,
  double side = 0,
  double nod = 0,
  double z = 10.5,
  Leg? rightLeg,
  Leg? leftLeg,
}) => Pose(
  hips: V(0, 0, z),
  up: lean(forward),
  front: lean(forward + 90),
  bend: bend,
  twist: twist,
  side: side,
  nod: nod,
  right: right,
  left: left,
  rightLeg:
      rightLeg ?? const Leg(V(9, 86, 9), knee: V.up, toes: V(0.1, 0.2, 1)),
  leftLeg: leftLeg,
);

/// On the left side at height [on], facing the front with the head to the left
/// as the figure sees it.
Pose onSide(
  Arm right, {
  required Arm left,
  double on = 0,
  double side = 0,
  double hips = 0,
  double turn = 0,
  Leg? rightLeg,
  Leg? leftLeg,
}) => Pose(
  hips: V(0, 0, on + 16.5 + hips),
  up: const V(-1, 0, 0),
  front: V(0, cos(turn * pi / 180), sin(turn * pi / 180)),
  side: side,
  right: right,
  left: left,
  rightLeg: rightLeg ?? Leg(V(85, 6, on + 24 + hips), toes: const V(0.5, 1, 0)),
  leftLeg: leftLeg ?? Leg(V(84, 0, on + 8), toes: const V(0.5, 1, 0)),
);

/// Leaning with the chest on the back of a bench at [degrees].
Pose chestDown(
  Stage s,
  double degrees,
  Arm right, {
  Arm? left,
  double nod = 0,
}) {
  s.incline(const V(0, 0, 45), degrees, facing: -V.front);
  final a = degrees * pi / 180;
  final up = V(0, cos(a), sin(a)), n = V(0, -sin(a), cos(a));
  return Pose(
    hips: const V(0, 0, 45) + up * 20 + n * 11.5,
    up: up,
    front: -n,
    nod: nod,
    right: right,
    left: left,
    rightLeg: Leg(
      V(23, -46 + degrees * 0.3, 11),
      knee: const V(0.5, 1, 0),
      toes: const V(0.3, 1, -0.3),
    ),
  );
}

/// The body in one line from the toes at height [feet] to the shoulders at
/// height [shoulder], which are over [y]. [pike] lifts the hips.
Pose plank(
  Arm right, {
  Arm? left,
  required double shoulder,
  double feet = 14,
  double y = 48,
  double x = 0,
  double apart = 9,
  double pike = 0,
  double twist = 0,
  double nod = -14,
  Leg? rightLeg,
  Leg? leftLeg,
}) {
  final slope = asin((shoulder - feet) / 134.5);
  // Lifted hips turn the upper body down around the shoulders.
  final upper = slope - pike * pi / 180;
  final hips = V(x, y - 48.5 * cos(upper), shoulder - 48.5 * sin(upper));
  final drop = hips.z - feet;
  return prone(
    right,
    left: left,
    hips: hips,
    tilt: upper * 180 / pi,
    twist: twist,
    nod: nod,
    rightLeg:
        rightLeg ??
        Leg(
          V(apart, hips.y - sqrt(max(0, 86.4 * 86.4 - drop * drop)), feet),
          toes: const V(0, 0.45, -1),
          knee: const V(0, 0, -1),
        ),
    leftLeg: leftLeg,
  );
}

/// Hanging from a bar at height [bar] with straight or bent arms: [pull] is how
/// far the shoulders are above the lowest position.
Pose hang(
  Arm right, {
  Arm? left,
  double bar = 230,
  double pull = 0,
  double y = 0,
  double forward = 0,
  double bend = 0,
  double nod = 0,
  double side = 0,
  Leg? rightLeg,
  Leg? leftLeg,
}) {
  final hips = V(0, y, bar - 113 + pull);
  return Pose(
    hips: hips,
    up: lean(forward),
    front: lean(forward + 90),
    bend: bend,
    nod: nod,
    side: side,
    right: right,
    left: left,
    rightLeg:
        rightLeg ??
        Leg(hips + const V(7, -6, -85), toes: const V(0.1, 0.7, -1)),
    leftLeg: leftLeg,
  );
}

/// Feet flat on the floor in front of someone lying down.
Leg planted({double x = 15, double y = 42, double z = ankleHeight}) =>
    Leg(V(x, y, z), toes: const V(0.15, 1, 0), knee: const V(0.1, 0.2, 1));

/// Legs out straight; [up] degrees above level, from hips at height [hips].
Leg straight(
  double up, {
  double hips = 10.5,
  double x = 9,
  double length = 86,
}) {
  final a = up * pi / 180;
  final d = V(0, cos(a), sin(a));
  return Leg(
    V(x, 0, hips) + d * length,
    knee: V(0, -sin(a), cos(a)),
    toes: V(0.1, -sin(a) * 0.8 + cos(a) * 0.5, cos(a) * 0.8 + sin(a) * 0.5),
  );
}

/// Face down on hands and feet or knees: the body runs from the feet at the
/// back to the head at the front.
Pose prone(
  Arm right, {
  Arm? left,
  required V hips,
  required double tilt,
  double bend = 0,
  double twist = 0,
  double nod = -20,
  Leg? rightLeg,
  Leg? leftLeg,
}) => Pose(
  hips: hips,
  up: lean(90 - tilt),
  front: lean(180 - tilt),
  bend: bend,
  twist: twist,
  nod: nod,
  right: right,
  left: left,
  rightLeg:
      rightLeg ??
      Leg(
        V(
          9,
          hips.y - sqrt(max(0, 86.4 * 86.4 - (hips.z - 14) * (hips.z - 14))),
          14,
        ),
        toes: const V(0, 0.45, -1),
        knee: const V(0, 0, -1),
      ),
  leftLeg: leftLeg,
);
