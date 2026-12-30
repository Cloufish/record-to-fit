import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'solids.dart';
import 'stage.dart';

const _narrow = 27.0, _wide = 46.0;

// ---- The positions of a clean, a snatch and a jerk. [g] is half the grip.

Pose _floor(double g) => stand(
  Arm(V(g, 14, 24), elbow: const V(1, -0.2, 0)),
  down: g > 40 ? 50 : 42,
  back: 26,
  forward: g > 40 ? 52 : 48,
  nod: -25,
);

Pose _knees(double g) => stand(
  Arm(V(g, 14, g > 40 ? 59 : 52), elbow: const V(1, -0.2, 0)),
  down: g > 40 ? 16 : 13,
  back: 26,
  forward: 46,
  nod: -22,
);

Pose _thighs(double g) => stand(
  Arm(V(g, 13, g > 40 ? 86 : 73), elbow: const V(1, -0.2, 0)),
  down: 7,
  back: 12,
  forward: 24,
  nod: -10,
);

/// Up on the toes with the elbows lifting.
Pose _pull(double g, {double z = 112}) => stand(
  Arm(V(g, 13, z), elbow: const V(1, -0.1, 0.9)),
  back: 2,
  forward: 3,
  heels: 7,
);

Leg _front([double y = 30]) =>
    Leg(V(11, y, ankleHeight), toes: const V(0.1, 1, 0));
Leg _behind([double y = -44]) =>
    Leg(V(-11, y, 14), toes: const V(-0.1, 1, -0.6), knee: const V(0, 1, -0.5));

Pose _squatting(
  Arm arm,
  double depth, {
  bool split = false,
  double nod = 0,
  double feet = 16,
}) => split
    ? stand(
        arm,
        down: 13 + depth * 0.4,
        forward: 2,
        rightLeg: _front(),
        leftLeg: _behind(),
      )
    : stand(
        arm,
        down: depth,
        back: depth * 0.5,
        forward: depth * 0.52,
        nod: nod - depth * 0.3,
        feet: feet,
        toes: 0.5,
      );

/// The bar on the front of the shoulders, elbows up.
Pose _rack(double depth, {bool split = false}) => _squatting(
  const Arm.chest(V(20, 12.5, 37), elbow: V(0.25, 1, 0.45)),
  depth,
  split: split,
);

/// The bar on the back.
Pose _onBack(double depth, {double g = 32}) => _squatting(
  Arm.chest(V(g, -11, 35.5), elbow: const V(0.3, -0.5, -1)),
  depth,
);

/// The bar above the head on straight arms, over the feet.
Pose _overhead(double g, double depth, {bool split = false}) {
  final u = 36 + sqrt(65.0 * 65 - (g - 16) * (g - 16));
  // Leaning forward takes the arms back over the middle of the feet.
  final a = split ? 0.0 : depth * 0.52 * pi / 180;
  return _squatting(
    Arm.chest(
      V(g, -4 - sin(a) * 34, u - (1 - cos(a)) * 40),
      elbow: const V(1, -0.1, 0),
    ),
    depth,
    split: split,
  );
}

Picture _lift(
  Pose Function() a,
  Pose Function() b,
  Pose Function() c, {
  int plates = 2,
  Eye? eye,
}) => Picture(eye ?? Eye(35, 9), (s) {
  s.barbell(s.man(s.pick(a, b, c)()).mid, plates: plates);
});

/// Lying on a flat bench with the feet on the floor.
Pose onBench(Arm right, {Arm? left}) =>
    supine(right, left: left, on: 45, rightLeg: planted(x: 25, y: 40));

const benchTop = V(0, -48, 45);

/// Sitting on a bench whose back is at [degrees].
Pose onIncline(Arm right, double degrees, {Arm? left, double nod = 0}) =>
    sit(right, left: left, forward: degrees - 90, nod: nod);

void inclineFor(Stage s, double degrees) =>
    s.incline(const V(0, -11, 45), degrees);

final barbellPictures = <String, Picture>{
  'power-clean': _lift(
    () => _floor(_narrow),
    () => _pull(_narrow),
    () => _rack(16),
  ),
  'clean': _lift(() => _floor(_narrow), () => _pull(_narrow), () => _rack(48)),
  'hang-clean': _lift(
    () => _thighs(_narrow),
    () => _pull(_narrow),
    () => _rack(16),
  ),
  'hang-clean-knees': _lift(
    () => _knees(_narrow),
    () => _pull(_narrow),
    () => _rack(16),
  ),
  'split-clean': _lift(
    () => _floor(_narrow),
    () => _pull(_narrow),
    () => _rack(16, split: true),
  ),
  'clean-and-jerk': _lift(
    () => _floor(_narrow),
    () => _rack(3),
    () => _overhead(_narrow, 4, split: true),
  ),
  'clean-and-press': _lift(
    () => _floor(_narrow),
    () => _rack(1),
    () => _overhead(_narrow, 1),
  ),
  'clean-pull': _lift(
    () => _floor(_narrow),
    () => _knees(_narrow),
    () => _pull(_narrow, z: 100),
  ),
  'snatch': _lift(
    () => _floor(_wide),
    () => _pull(_wide),
    () => _overhead(_wide, 46),
  ),
  'power-snatch': _lift(
    () => _floor(_wide),
    () => _pull(_wide),
    () => _overhead(_wide, 15),
  ),
  'hang-snatch': _lift(
    () => _thighs(_wide),
    () => _pull(_wide),
    () => _overhead(_wide, 46),
  ),
  'hang-snatch-knees': _lift(
    () => _knees(_wide),
    () => _pull(_wide),
    () => _overhead(_wide, 46),
  ),
  'muscle-snatch': _lift(
    () => _floor(_wide),
    () => _pull(_wide),
    () => _overhead(_wide, 1),
  ),
  'split-snatch': _lift(
    () => _floor(_wide),
    () => _pull(_wide),
    () => _overhead(_wide, 8, split: true),
  ),
  'snatch-deadlift': _lift(
    () => _floor(_wide),
    () => _knees(_wide),
    () => stand(const Arm(V(_wide, 12, 88), elbow: V(1, -0.2, 0))),
  ),
  'snatch-pull': _lift(
    () => _floor(_wide),
    () => _knees(_wide),
    () => _pull(_wide, z: 104),
  ),
  'snatch-balance': _lift(
    () => _onBack(1, g: 44),
    () => _onBack(14, g: 44),
    () => _overhead(_wide, 46),
  ),
  'split-jerk': _lift(
    () => _rack(1),
    () => _rack(13),
    () => _overhead(_narrow, 4, split: true),
  ),
  'power-jerk': _lift(
    () => _rack(1),
    () => _rack(13),
    () => _overhead(_narrow, 10),
  ),
  'squat-jerk': _lift(
    () => _rack(1),
    () => _rack(13),
    () => _overhead(_narrow, 40),
  ),
  'jerk-dip': _lift(() => _rack(1), () => _rack(9), () => _rack(18)),
  'press-behind-neck': _lift(
    () => _onBack(1),
    () => stand(const Arm.chest(V(34, -5, 62), elbow: V(1, -0.2, -0.6))),
    () => _overhead(32, 1),
    plates: 1,
  ),
  'push-press-behind-neck': _lift(
    () => _onBack(1),
    () => _onBack(14),
    () => _overhead(32, 1),
  ),
  'bradford-press': _lift(
    () => stand(const Arm.chest(V(30, 14, 38), elbow: V(0.6, 0.3, -1))),
    () => stand(const Arm.chest(V(34, 2, 68), elbow: V(1, 0, -0.6))),
    () => _onBack(1, g: 34),
    plates: 1,
  ),
  'jump-squat-barbell': _lift(() => _onBack(1), () => _onBack(24), () {
    final p = _onBack(1);
    return Pose(
      hips: p.hips + const V(0, 0, 20),
      right: p.right,
      rightLeg: const Leg(V(12, -4, 30), toes: V(0.2, 0.6, -1)),
    );
  }, plates: 1),
  'deficit-deadlift': Picture(Eye(35, 9), (s) {
    s.box(const V(0, 2, 5), const V(58, 40, 10));
    final p = s.pick(
      stand(
        const Arm(V(27, 13, 31), elbow: V(1, -0.2, 0)),
        down: 50,
        back: 28,
        forward: 54,
        nod: -25,
        floor: 10,
      ),
      stand(
        const Arm(V(27, 14, 60), elbow: V(1, -0.2, 0)),
        down: 13,
        back: 24,
        forward: 42,
        nod: -18,
        floor: 10,
      ),
      stand(const Arm(V(27, 12, 88), elbow: V(1, -0.2, 0)), floor: 10),
    );
    s.barbell(s.man(p).mid, plates: 2);
  }),
  'floor-press': Picture(Eye(50, 20), (s) {
    final f = s.man(
      supine(
        Arm.chest(V(27, s.pick(17, 40, 63), 28), elbow: const V(1, -0.6, -0.5)),
        rightLeg: planted(y: 46),
      ),
    );
    s.barbell(f.mid);
  }),
  'close-grip-ez-press': Picture(Eye(50, 20), (s) {
    s.bench(benchTop);
    final f = s.man(
      onBench(
        Arm.chest(V(11, s.pick(16, 40, 63), 25), elbow: const V(0.7, -0.6, -1)),
      ),
    );
    s.barbell(f.mid, half: 56, plate: 13, ez: true);
  }),
  'cambered-row': Picture(Eye(65, 12), (s) {
    // Face down on a high bench.
    s.bench(const V(0, 30, 88));
    final f = s.man(
      prone(
        Arm.chest(V(26, s.pick(62, 40, 20), 26), elbow: const V(0.8, -1, -0.3)),
        hips: const V(0, 0, 98.5),
        tilt: 0,
        nod: -12,
        rightLeg: const Leg(
          V(10, -84, 92),
          toes: V(0, -0.6, -1),
          knee: V(0, 0, -1),
        ),
      ),
    );
    s.barbell(f.mid, half: 66, plate: 14);
  }),
  'barbell-side-bend': Picture(Eye(12, 8), (s) {
    final f = s.man(
      stand(
        const Arm.chest(V(32, -11, 35.5), elbow: V(0.3, -0.5, -1)),
        side: s.pick(0, 14, 28),
        feet: 17,
      ),
    );
    s.barbell(f.mid, dir: f.right.grip - f.left.grip);
  }),
  'reverse-preacher-curl': Picture(Eye(40, 12), (s) {
    s
      ..pad(
        const V(0, 46, 58),
        const V(0, 20, 94),
        const V(0, 1, 0.75),
        width: 56,
      )
      ..post(const V(0, 26, 3), const V(0, 26, 72))
      ..post(const V(-26, 26, 3), const V(26, 26, 3))
      ..box(const V(0, 0, 41), const V(30, 32, 8), edge: 2)
      ..post(const V(0, 0, 3), const V(0, 0, 37))
      ..post(const V(0, -14, 3), const V(0, 40, 3));
    final a = s.pick(-32.0, 20.0, 78.0) * pi / 180;
    const elbow = V(20, 41, 82);
    final f = s.man(
      sit(
        Arm(elbow + V(-0.05, cos(a), sin(a)) * 34, elbow: const V(0, 0.6, -1)),
        forward: 18,
        feet: 30,
        reach: 38,
        bend: 8,
      ),
    );
    s.barbell(f.mid, half: 58, plate: 11);
  }),
  'shrug-behind-back': Picture(Eye(205, 10), (s) {
    final up = s.pick(0.0, 2.5, 5.0);
    final f = s.man(
      stand(Arm(V(25, -15, 82 + up), elbow: const V(1, -0.4, 0.2)), back: -2),
    );
    s.barbell(f.mid);
  }),
  'seated-good-morning': Picture(Eye(60, 12), (s) {
    s.bench(const V(0, -8, 45), length: 80);
    final f = s.man(
      sit(
        const Arm.chest(V(32, -11, 35.5), elbow: V(0.3, -0.5, -1)),
        forward: s.pick(4, 26, 50),
        nod: s.pick(0, -8, -16),
        feet: 26,
      ),
    );
    s.barbell(f.mid);
  }),
  'elevated-back-lunge': Picture(Eye(65, 9), (s) {
    s.box(const V(0, 4, 7), const V(56, 44, 14));
    const arm = Arm.chest(V(32, -11, 35.5), elbow: V(0.3, -0.5, -1));
    const front = Leg(V(11, 0, 22));
    final f = s.man(
      s.pick(
        stand(arm, floor: 14),
        stand(
          arm,
          floor: 14,
          down: 28,
          back: 14,
          forward: 6,
          rightLeg: front,
          leftLeg: const Leg(
            V(-11, -52, 16),
            toes: V(0, 1, -0.8),
            knee: V(0, 1, -0.6),
          ),
        ),
        stand(
          arm,
          floor: 14,
          down: 48,
          back: 20,
          forward: 9,
          rightLeg: front,
          leftLeg: const Leg(
            V(-11, -62, 15),
            toes: V(0, 1, -0.9),
            knee: V(0, 1, -1),
          ),
        ),
      ),
    );
    s.barbell(f.mid);
  }),
  'landmine-180': Picture(Eye(20, 12), (s) {
    final x = s.pick(34.0, 0.0, -34.0);
    final hands = V(x * 0.85, 34, s.pick(96, 142, 96));
    s.man(
      stand(
        Arm(hands + const V(3, 2, -5), elbow: const V(1, -0.3, -0.4)),
        left: Arm(hands + const V(-3, -2, 5), elbow: const V(-1, -0.3, -0.4)),
        twist: s.pick(24, 0, -24),
        feet: 24,
        down: 5,
      ),
    );
    const base = V(0, 150, 3);
    final d = (hands - base).unit;
    s
      ..rod(base, hands + d * 14, 1.7)
      ..disc(hands - d * 24, d)
      ..box(base, const V(22, 22, 6));
  }),
  'front-raise-overhead': Picture(Eye(50, 8), (s) {
    final a = s.pick(-86.0, 0.0, 84.0) * pi / 180;
    final f = s.man(
      stand(
        Arm.chest(
          V(
            18,
            -1 + 65 * cos(a) + (a < -1 ? 9 : 0),
            33.5 + 65 * sin(a) + (a > 1 ? 3 : 0),
          ),
          elbow: const V(1, 0, -0.2),
        ),
      ),
    );
    s.barbell(f.mid, plate: 11, half: 60);
  }),
  'seated-barbell-twist': Picture(Eye(15, 14), (s) {
    s.bench(const V(0, -8, 45), length: 80);
    final f = s.man(
      sit(
        const Arm.chest(V(38, -11, 35.5), elbow: V(0.3, -0.5, -1)),
        twist: s.pick(38, 0, -38),
        feet: 24,
      ),
    );
    s.barbell(f.mid, dir: f.right.grip - f.left.grip, half: 70, plate: 8);
  }),
  'kneeling-squat': Picture(Eye(65, 9), (s) {
    final d = s.pick(0.0, 14.0, 30.0);
    final f = s.man(
      Pose(
        hips: V(0, -d * 0.9, 51 - d * 0.95),
        up: lean(d * 0.8),
        front: lean(90 + d * 0.8),
        right: const Arm.chest(V(32, -11, 35.5), elbow: V(0.3, -0.5, -1)),
        rightLeg: const Leg(
          V(14, -42, 5),
          toes: V(0, -1, -0.05),
          knee: V(0, 1, 0),
        ),
      ),
    );
    s.barbell(f.mid);
  }),

  // ---- Smith machine
  'smith-shoulder-press': Picture(Eye(35, 9), (s) {
    s.incline(const V(0, -11, 45), 84);
    final z = s.pick(114.0, 138.0, 163.0);
    s
      ..man(sit(Arm(V(30, 9, z), elbow: const V(1, 0.1, -1)), forward: -5))
      ..smith(V(0, 9, z), height: 200);
  }),
  'smith-calf-raise': Picture(Eye(40, 9), (s) {
    s.box(const V(0, 13, 5), const V(56, 22, 10));
    final h = s.pick(0.0, 6.0, 12.0);
    final f = s.man(
      stand(
        const Arm.chest(V(32, -11, 35.5), elbow: V(0.3, -0.5, -1)),
        floor: 4 + h,
        rightLeg: Leg(V(11, 0, 12 + h), toes: V(0.1, 1, 0.3 - h * 0.075)),
      ),
    );
    s.smith(f.mid);
  }),
  'smith-decline-press': Picture(Eye(50, 14), (s) {
    s
      ..pad(const V(0, 6, 54), const V(0, -92, 26), const V(0, -0.27, 1))
      ..post(const V(0, 0, 3), const V(0, 0, 46))
      ..post(const V(0, -76, 3), const V(0, -76, 24))
      ..post(const V(0, -80, 3), const V(0, 40, 3))
      ..rod(const V(-22, 38, 44), const V(22, 38, 44), 4.5)
      ..post(const V(0, 38, 3), const V(0, 38, 42));
    final z = s.pick(54.0, 77.0, 100.0);
    s
      ..man(
        Pose(
          hips: const V(0, -4, 63),
          up: const V(0, -1, -0.29),
          front: const V(0, -0.29, 1),
          nod: 10,
          right: Arm(V(28, -42, z), elbow: const V(1, -0.6, -0.4)),
          rightLeg: const Leg(
            V(12, 48, 38),
            toes: V(0.1, 0.8, 0.5),
            knee: V(0, 0.3, 1),
          ),
        ),
      )
      ..smith(V(0, -42, z), height: 150);
  }),
  'finger-curl': Picture(Eye(40, 9), (s) {
    // The bar rolls down to the fingertips and back into the fists.
    final open = s.t < 0.75;
    final f = s.man(
      stand(
        Arm.reach(
          V(2, s.pick(20, 21, 26), s.pick(-55, -54, -51)),
          elbow: const V(0.4, -1, 0),
          hand: open ? Hand.flat : Hand.fist,
          fingers: s.pick(const V(0, 0.45, -1), const V(0, 1, -0.5), V.front),
          bar: -V.right,
          cock: open ? 0 : 38,
        ),
        feet: 17,
      ),
    );
    final at = f.mid;
    s.barbell(s.pick(at + const V(0, 11, -12), at + const V(0, 11, -2), at));
  }),
  'bar-wrist-roll': Picture(Eye(34, 10), (s) {
    // One wrist up, then the other, like wringing a towel.
    final x = s.pick(1.0, 0.0, -1.0);
    Arm arm(double cock) => Arm.chest(
      const V(20, 34, 8),
      elbow: const V(0.3, -1, -0.5),
      cock: cock,
    );
    final f = s.man(stand(arm(34 * x), left: arm(-34 * x).mirrored));
    s.barbell(f.mid, dir: f.rightFist - f.leftFist);
  }),
  'squat-plate-mover': Picture(Eye(54, 14), (s) {
    // Squat with a foot on the plate, then stand and slide it over.
    s.disc(V(s.pick(27, 27, 4), 4, 2.2), V.up, r: 18, thick: 4);
    final p = s.pick(_onBack(1), _onBack(50), _onBack(4));
    final (right, left) = s.pick(
      (const V(27, 0, 12.4), const V(-20, 0, ankleHeight)),
      (const V(27, 0, 12.4), const V(-20, 0, ankleHeight)),
      (const V(4, 0, 12.4), const V(-20, 0, ankleHeight)),
    );
    final f = s.man(
      Pose(
        hips: V(s.pick(3.5, 3.5, -10), p.hips.y, p.hips.z - s.pick(1, 0, 0)),
        up: p.up,
        front: p.front,
        bend: p.bend,
        nod: p.nod,
        right: p.right,
        left: p.left,
        rightLeg: Leg(right, knee: p.rightLeg.knee, toes: const V(0.35, 1, 0)),
        leftLeg: Leg(left, knee: p.leftLeg.knee, toes: const V(-0.35, 1, 0)),
      ),
    );
    s.barbell(f.mid);
  }),
};
