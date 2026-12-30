import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'scenes_abs.dart' show beside, crossed, tucked;
import 'scenes_dumbbell.dart' show idle, onHip;
import 'solids.dart';
import 'stage.dart';

/// A flat hand on the floor, or on something [z] high.
Arm palm(double x, double y, {double z = 0, V elbow = const V(1, -0.9, 0)}) =>
    Arm(
      V(x, y, z + 4),
      elbow: elbow,
      hand: Hand.flat,
      fingers: const V(0.1, 1, 0),
    );

const _ceiling = 300.0;

/// Leaning back in straps with the heels on the floor; [a] degrees from upright.
Pose _leanBack(double a, Arm right) {
  final r = a * pi / 180;
  final up = V(0, -sin(r), cos(r));
  const ankle = V(9, 95, 9);
  return Pose(
    hips: const V(0, 95, 9) + up * 86.6,
    up: up,
    front: V(0, cos(r), sin(r)),
    right: right,
    nod: 6,
    rightLeg: Leg(ankle, toes: V(0.1, 0.5, 1), knee: V(0, cos(r), sin(r))),
  );
}

/// In rings, hands at height [z]: hanging below or supported above them.
Pose _onRings(
  Arm right,
  double shoulder, {
  double y = 0,
  double forward = 0,
  Leg? legs,
  double nod = 0,
}) {
  final u = lean(forward);
  final hips = V(0, y, shoulder) - u * 48.5;
  return Pose(
    hips: hips,
    up: u,
    front: lean(forward + 90),
    right: right,
    nod: nod,
    rightLeg:
        legs ?? Leg(hips + const V(6, -14, -84), toes: const V(0.1, 0.6, -1)),
  );
}

const _hangingFeet = V(6, -40, -58);

final bodyPictures = <String, Picture>{
  'body-up': Picture(Eye(62, 10), (s) {
    s.man(
      plank(
        s.pick(
          const Arm(
            V(17, 80, 6),
            elbow: V(0.2, 1, -0.3),
            hand: Hand.flat,
            fingers: V.front,
          ),
          palm(20, 70, elbow: const V(0.3, 1, -0.6)),
          palm(20, 60, elbow: const V(0.3, 1, -0.6)),
        ),
        shoulder: s.pick(36, 50, 62),
      ),
    );
  }),
  'bar-triceps-press': Picture(Eye(64, 8), (s) {
    s.highBar(108, y: 58, half: 54);
    final a = s.pick(60.0, 54.0, 47.0) * pi / 180;
    s.man(
      plank(
        const Arm(V(14, 58, 108), elbow: V(0.2, 0.6, -1)),
        shoulder: 14 + 134.5 * sin(a),
        y: -67 + 134.5 * cos(a),
        nod: -4,
      ),
    );
  }),
  'dumbbell-close-push-up': Picture(Eye(50, 14), (s) {
    s
      ..dumbbell(const V(0, 50, 13), V.up)
      ..man(
        plank(
          const Arm(
            V(6, 47, 30),
            elbow: V(0.5, 0.2, -1),
            hand: Hand.flat,
            fingers: V(-0.7, 1, 0),
          ),
          shoulder: s.pick(88, 68, 50),
          y: 48,
        ),
      );
  }),
  'reverse-grip-incline-push-up': Picture(Eye(60, 8), (s) {
    s.highBar(76, y: 52, half: 56);
    final a = s.pick(52.0, 43.0, 34.0) * pi / 180;
    s.man(
      plank(
        const Arm(V(20, 52, 76), elbow: V(0.2, 0.7, -1), bar: V(-1, 0, 0)),
        shoulder: 14 + 134.5 * sin(a),
        y: -58 + 134.5 * cos(a),
        nod: -8,
      ),
    );
  }),
  'push-up-side-plank': Picture(Eye(38, 14), (s) {
    if (s.t < 1) {
      s.man(plank(palm(27, 50), shoulder: s.pick(26, 60, 60)));
      return;
    }
    // On the left hand, the chest turned to the figure's right.
    const u = V(0, 0.93, 0.37);
    s.man(
      Pose(
        hips: const V(0, 0, 44),
        up: u,
        front: V.right,
        right: const Arm.reach(
          V(0, -4, 60),
          elbow: V(1, 0, 0),
          hand: Hand.relaxed,
        ),
        left: const Arm(
          V(4, 44, 5),
          elbow: V(-1, 0, 0),
          hand: Hand.flat,
          fingers: V(1, 0.2, 0),
        ),
        rightLeg: const Leg(V(2, -80, 20), toes: V(1, 0, -0.1)),
        leftLeg: const Leg(V(6, -79, 9), toes: V(1, 0, -0.1)),
      ),
    );
  }),
  'one-arm-push-up': Picture(Eye(40, 14), (s) {
    s.man(
      plank(
        palm(10, 50, elbow: const V(1, -0.6, 0)),
        left: const Arm.chest(
          V(-4, -14, 6),
          elbow: V(-1, -0.3, 0),
          hand: Hand.relaxed,
        ),
        shoulder: s.pick(60, 44, 28),
        apart: 26,
        twist: s.pick(-4, -2, 0),
      ),
    );
  }),
  'push-up-shift': Picture(Eye(14, 24), (s) {
    final x = s.pick(13.0, 0.0, -13.0);
    s.man(plank(palm(33, 50), left: palm(33, 50).mirrored, shoulder: 33, x: x));
  }),
  'floor-less-hyperextension': Picture(Eye(66, 10), (s) {
    s.bench(const V(0, -52, 45), length: 116);
    final a = s.pick(166.0, 128.0, 92.0);
    s.man(
      Pose(
        hips: const V(0, 0, 56),
        up: lean(a),
        front: lean(a + 90),
        right: crossed,
        nod: -6,
        rightLeg: const Leg(
          V(9, -85, 54),
          toes: V(0, -1, -0.2),
          knee: V(0, 0, -1),
        ),
      ),
    );
  }),
  'standing-leg-lift': Picture(Eye(76, 8), (s) {
    s
      ..post(const V(0, 46, 3), const V(0, 46, 108))
      ..post(const V(-24, 46, 3), const V(24, 46, 3))
      ..rod(const V(-22, 46, 108), const V(22, 46, 108), 2.4);
    s.man(
      stand(
        const Arm(V(13, 46, 108), elbow: V(0.6, -0.6, -1)),
        forward: s.pick(2, 6, 10),
        back: 2,
        rightLeg: s.pick(
          const Leg(V(10, 0, 9)),
          const Leg(V(10, -38, 18), toes: V(0, 0.8, -0.6)),
          const Leg(V(10, -66, 40), toes: V(0, 0.5, -1)),
        ),
        leftLeg: const Leg(V(-10, 2, ankleHeight)),
      ),
    );
  }),
  'step-up-knee-raise': Picture(Eye(56, 9), (s) {
    s.box(const V(0, 52, 18), const V(50, 40, 36));
    s.man(
      s.pick(
        stand(idle.mirrored, forward: 4, down: 2),
        Pose(
          hips: const V(0, 16, 100),
          up: lean(16),
          front: lean(106),
          right: const Arm.chest(V(24, 18, 6), hand: Hand.relaxed),
          left: const Arm.chest(V(-24, -16, -14), hand: Hand.relaxed),
          rightLeg: const Leg(V(10, 50, 44)),
          leftLeg: const Leg(V(-10, -14, 18), toes: V(0, 1, -0.7)),
        ),
        Pose(
          hips: const V(0, 48, 130),
          right: const Arm.chest(V(24, -14, -10), hand: Hand.relaxed),
          left: const Arm.chest(V(-22, 22, 14), hand: Hand.relaxed),
          rightLeg: const Leg(V(10, 50, 44)),
          leftLeg: const Leg(V(-10, 78, 98), toes: V(0, 1, -0.3)),
        ),
      ),
    );
  }),
  'hanging-knee-sprint': Picture(Eye(50, 6), (s) {
    s.highBar(230, half: 52);
    const up = Leg(V(8, 34, 94), toes: V(0, 0.8, -0.8), knee: V(0, 1, 1));
    s.man(
      hang(
        const Arm(V(25, 0, 230), elbow: V(1, 0.2, -0.3)),
        y: -4,
        rightLeg: s.pick(up, null, null),
        leftLeg: s.pick(
          const Leg(V(-7, -10, 32), toes: V(0, 0.7, -1)),
          null,
          up.mirrored,
        ),
      ),
    );
  }),
  'one-arm-chin-up': Picture(Eye(35, 6), (s) {
    s.highBar(230, half: 52);
    s.man(
      hang(
        const Arm(V(10, 0, 230), elbow: V(0.5, 1, -0.6), bar: V(-1, 0, 0)),
        left: const Arm.chest(
          V(-28, 6, -20),
          elbow: V(-1, -0.6, 0),
          hand: Hand.relaxed,
        ),
        pull: s.pick(0, 26, 50),
        y: -s.pick(3.0, 12.0, 12.0),
        side: s.pick(4, 2, 0),
        rightLeg: Leg(
          V(7, -36, s.pick(58, 84, 108)),
          toes: const V(0, 0.2, -1),
        ),
      ),
    );
  }),
  'side-to-side-chin': Picture(Eye(16, 6), (s) {
    s.highBar(230, half: 60);
    final x = s.pick(15.0, 0.0, -15.0);
    final p = hang(
      const Arm(V(40, 0, 230), elbow: V(1, 0.2, -1)),
      pull: s.pick(46, 8, 46),
      y: -10,
      forward: -8,
    );
    s.man(
      Pose(
        hips: p.hips + V(x, 0, 0),
        up: p.up,
        front: p.front,
        right: p.right,
        left: p.left,
        rightLeg: Leg(
          p.hips + V(x, 0, 0) + _hangingFeet,
          toes: const V(0, 0.2, -1),
        ),
      ),
    );
  }),
  'sternum-chin': Picture(Eye(66, 6), (s) {
    s.highBar(230, half: 52);
    s.man(
      hang(
        const Arm(V(18, 0, 230), elbow: V(0.4, 0.2, -1), bar: V(-1, 0, 0)),
        pull: s.pick(2, 30, 56),
        y: s.pick(2, 14, 26),
        forward: s.pick(-14, -34, -52),
        bend: -s.pick(4.0, 8.0, 10.0),
        nod: -10,
        rightLeg: s.pick(
          const Leg(V(6, 44, 42), toes: V(0, 0.8, -0.5)),
          const Leg(V(6, 70, 76), toes: V(0, 0.9, -0.2)),
          const Leg(V(6, 92, 116), toes: V(0, 0.9, 0.1)),
        ),
      ),
    );
  }),
  'band-pull-up': Picture(Eye(30, 6), (s) {
    s.highBar(230, half: 54);
    final pull = s.pick(0.0, 24.0, 48.0);
    final feet = V(0, 6, 52 + pull * 1.05);
    s
      ..man(
        hang(
          const Arm(V(30, 0, 230), elbow: V(1, 0.1, -1)),
          pull: pull,
          y: -s.pick(3.0, 10.0, 10.0),
          rightLeg: Leg(
            feet + const V(5, -4, 4),
            toes: const V(0, 1, -0.2),
            knee: const V(0.3, 1, 0),
          ),
        ),
      )
      ..band([const V(3, 0, 230), feet + const V(3, 2, -4)])
      ..band([const V(-3, 0, 230), feet + const V(-3, 2, -4)]);
  }),
  'weighted-bench-dip': Picture(Eye(58, 12), (s) {
    s
      ..bench(const V(0, -32, 45), along: V.right, length: 90)
      ..bench(const V(0, 76, 45), along: V.right, length: 90);
    final z = s.pick(64.0, 46.0, 29.0);
    final f = s.man(
      Pose(
        hips: V(0, -8, z),
        right: const Arm(V(22, -24, 47), elbow: V(0.2, -1, 0), bar: V.right),
        up: lean(-4),
        front: lean(86),
        rightLeg: const Leg(V(8, 74, 50), toes: V(0.1, 0.3, 1), knee: V.up),
      ),
    );
    // On the thighs.
    final knee = f.knee(f.pose.rightLeg, 1), hip = f.hipJoint(1);
    final n = V.right.cross(knee - hip).unit,
        at = hip.lerp(knee, 0.62) + n * 11;
    s.disc(V(0, at.y, at.z), n, r: 14);
  }),
  'muscle-up': Picture(Eye(42, 6), (s) {
    const z = 200.0;
    final f = s.man(
      s.pick(
        _onRings(
          const Arm(V(20, 4, z), elbow: V(0.6, 0.6, -1), bar: V(0.5, 1, 0)),
          z - 60,
        ),
        _onRings(
          const Arm(V(20, 4, z), elbow: V(0.4, -1, 0), bar: V(0.3, 1, 0)),
          z + 2,
          y: -12,
          forward: 22,
          legs: const Leg(V(6, -34, 84), toes: V(0, 0.6, -1)),
        ),
        _onRings(
          const Arm(V(24, 4, z), elbow: V(0.5, -1, 0), bar: V.front),
          z + 62,
        ),
      ),
    );
    s
      ..ring(f.rightFist, const V(24, 4, _ceiling))
      ..ring(f.leftFist, const V(-24, 4, _ceiling));
  }),
  'kipping-muscle-up': Picture(Eye(66, 6), (s) {
    const z = 200.0;
    final f = s.man(
      s.pick(
        _onRings(
          const Arm(V(20, 4, z), elbow: V(0.6, 0.6, -1), bar: V(0.5, 1, 0)),
          z - 58,
          y: 14,
          forward: -8,
          legs: const Leg(V(6, -46, 30), toes: V(0, -0.4, -1)),
        ),
        _onRings(
          const Arm(V(20, 4, z), elbow: V(0.4, -0.6, -1), bar: V(0.3, 1, 0)),
          z - 38,
          y: -36,
          forward: -30,
          legs: const Leg(V(6, 52, 128), toes: V(0, 1, 0.2), knee: V.up),
        ),
        _onRings(
          const Arm(V(24, 4, z), elbow: V(0.5, -1, 0), bar: V.front),
          z + 62,
        ),
      ),
    );
    s
      ..ring(f.rightFist, const V(24, 4, _ceiling))
      ..ring(f.leftFist, const V(-24, 4, _ceiling));
  }),
  'ring-dip': Picture(Eye(42, 6), (s) {
    const z = 110.0;
    final f = s.man(
      _onRings(
        Arm(
          V(s.pick(23, 24, 25), 4, z),
          elbow: const V(0.5, -1, 0),
          bar: V.front,
        ),
        z + s.pick(62, 44, 24),
        y: s.pick(0, 6, 12),
        forward: s.pick(2, 10, 18),
        legs: s.pick(
          const Leg(V(6, -26, 42), toes: V(0, 0.4, -1)),
          const Leg(V(6, -38, 28), toes: V(0, 0.4, -1)),
          const Leg(V(6, -46, 14), toes: V(0, 0.2, -1)),
        ),
      ),
    );
    s
      ..ring(f.rightFist, const V(24, 4, 230))
      ..ring(f.leftFist, const V(-24, 4, 230));
  }),
  'rope-climb': Picture(Eye(40, 6), (s) {
    s.band([const V(0, 20, 0), const V(0, 20, 290)]);
    final up = s.pick(0.0, 16.0, 44.0);
    s.man(
      Pose(
        hips: V(0, 0, 100 + up),
        bend: 4,
        right: Arm(
          V(0, 20, s.pick(208, 208, 248)),
          elbow: const V(1, 0.2, -1),
          bar: V.up,
        ),
        left: Arm(
          V(0, 20, s.pick(192, 192, 232)),
          elbow: const V(-1, 0.2, -1),
          bar: V.up,
        ),
        rightLeg: Leg(
          V(3, 20, s.pick(28, 70, 72)),
          toes: const V(-0.4, 1, -0.4),
          knee: const V(0.7, 1, 0),
        ),
        leftLeg: Leg(
          V(-4, 24, s.pick(24, 66, 68)),
          toes: const V(0.4, 1, -0.4),
          knee: const V(-0.7, 1, 0),
        ),
      ),
    );
  }),
  'strap-row': Picture(Eye(66, 8), (s) {
    final f = s.man(
      _leanBack(
        s.pick(72, 60, 48),
        s.pick(
          const Arm(V(17, -22, 107), elbow: V(1, -0.6, -0.5), bar: V.front),
          const Arm(V(19, -10, 104), elbow: V(0.8, -1, -0.3), bar: V.front),
          const Arm.chest(V(23, 7, 24), elbow: V(0.6, -1, -0.3), bar: V.front),
        ),
      ),
    );
    s
      ..strap(f.rightFist, const V(15, 6, 236), bar: V.front)
      ..strap(f.leftFist, const V(-15, 6, 236), bar: V.front);
  }),
  'strap-push-up': Picture(Eye(62, 10), (s) {
    final f = s.man(
      plank(
        Arm(V(s.pick(20, 25, 28), 50, 34), elbow: const V(1, -0.8, 0)),
        shoulder: s.pick(97, 76, 56),
      ),
    );
    s
      ..strap(f.rightFist, const V(26, 84, 236))
      ..strap(f.leftFist, const V(-26, 84, 236));
  }),
  'strap-split-squat': Picture(Eye(66, 9), (s) {
    final d = s.pick(4.0, 24.0, 44.0);
    final ankle = V(-10, -52 - d * 0.2, 40);
    s
      ..man(
        stand(
          onHip.mirrored,
          down: d,
          forward: 4,
          back: d * 0.2,
          rightLeg: const Leg(V(10, 18, ankleHeight)),
          leftLeg: Leg(
            ankle,
            toes: const V(0, -0.4, -1),
            knee: const V(0, 1, -0.4),
          ),
        ),
      )
      ..solids.add(Ring(400, ankle + const V(0, 0, 1), V.front, 6, 1.2))
      ..band([ankle + const V(0, 0, 7), const V(-10, -56, 236)]);
  }),
  'heel-slide': Picture(Eye(64, 12), (s) {
    s.man(
      supine(
        beside,
        hips: 9,
        raise: -8,
        rightLeg: s.pick(
          const Leg(V(10, 84, 6), toes: V(0, 0.2, 1), knee: V.up),
          const Leg(V(10, 66, 6), toes: V(0, 0.4, 1), knee: V.up),
          const Leg(V(10, 42, 6), toes: V(0, 0.6, 0.9), knee: V.up),
        ),
        leftLeg: const Leg(V(-10, 84, 6), toes: V(0, 0.2, 1), knee: V.up),
      ),
    );
  }),
  'ball-leg-curl': Picture(Eye(66, 12), (s) {
    final y = s.pick(84.0, 66.0, 46.0);
    s
      ..ball(V(0, y - 6, 27), 27)
      ..man(
        supine(
          beside,
          hips: s.pick(22, 27, 34),
          raise: -s.pick(24.0, 30.0, 38.0),
          nod: 26,
          rightLeg: Leg(
            V(9, y, s.pick(58, 58, 58)),
            toes: s.pick(
              const V(0, 0.4, 1),
              const V(0, 0.8, 0.8),
              const V(0, 1, 0.1),
            ),
            knee: V.up,
          ),
        ),
      );
  }),
  'ball-hip-bridge': Picture(Eye(62, 12), (s) {
    s.ball(const V(0, -44, 27), 27);
    final low = s.pick(24.0, 12.0, 0.0);
    // The shoulders stay on the ball while the hips come up.
    final hips = V(0, 4 - low * 0.4, 54 - low);
    final to = const V(0, -44, 63) - hips;
    final u = V(0, to.y, to.z).unit;
    s.man(
      Pose(
        hips: hips,
        up: u,
        front: V(0, u.z, -u.y),
        nod: 14,
        right: crossed,
        rightLeg: const Leg(
          V(16, 54, ankleHeight),
          toes: V(0.15, 1, 0),
          knee: V(0.1, 0.4, 1),
        ),
      ),
    );
  }),
  'ball-torso-rotation': Picture(Eye(16, 10), (s) {
    final x = s.pick(1.0, 0.0, -1.0);
    final at = V(54 * x, 58 - 26 * x * x, 136);
    s
      ..ball(at, 24)
      ..man(
        stand(
          Arm(
            at + (x < 0 ? const V(14, -12, -12) : const V(10, -17, -10)),
            elbow: const V(1, -0.4, -0.6),
            hand: Hand.flat,
            fingers: V(-0.2 + 0.6 * x, 1, 0.2),
          ),
          left: Arm(
            at + (x > 0 ? const V(-14, -12, -12) : const V(-10, -17, -10)),
            elbow: const V(-1, -0.4, -0.6),
            hand: Hand.flat,
            fingers: V(0.2 + 0.6 * x, 1, 0.2),
          ),
          twist: 46 * x,
          feet: 20,
          down: 3,
        ),
      );
  }),
  'balance-board': Picture(Eye(20, 10), (s) {
    final a = s.pick(-9.0, 0.0, 9.0) * pi / 180;
    s
      ..solids.add(Rod(500, const V(0, -16, 8), const V(0, 16, 8), 8))
      ..box(const V(0, 0, 18), const V(84, 26, 3), ax: V(cos(a), 0, sin(a)));
    double z(double x) => 20 + x * sin(a) + ankleHeight;
    s.man(
      stand(
        Arm.chest(
          V(58, 8, 26 + 12 * sin(a) * -6),
          elbow: const V(1, -0.3, -0.4),
          hand: Hand.relaxed,
        ),
        left: Arm.chest(
          V(-58, 8, 26 + 12 * sin(a) * 6),
          elbow: const V(-1, -0.3, -0.4),
          hand: Hand.relaxed,
        ),
        down: 12,
        back: 4,
        floor: 19,
        forward: 6,
        side: a * -50,
        rightLeg: Leg(V(27, 0, z(27)), toes: const V(0.2, 1, 0)),
        leftLeg: Leg(V(-27, 0, z(-27)), toes: const V(-0.2, 1, 0)),
      ),
    );
  }),
  'rolling-flye': Picture(Eye(24, 24), (s) {
    final x = s.pick(20.0, 34.0, 50.0);
    final f = s.man(
      plank(
        Arm(V(x, 50, 16), elbow: const V(0.6, -0.4, -1), bar: V.front),
        shoulder: s.pick(78, 72, 58),
      ),
    );
    s
      ..barbell(f.rightFist, dir: V.front, half: 40, plate: 14)
      ..barbell(f.leftFist, dir: V.front, half: 40, plate: 14);
  }),
  'chest-squeeze': Picture(Eye(28, 8), (s) {
    s.man(
      stand(
        const Arm.chest(
          V(2.5, 34, 24),
          elbow: V(1, -0.2, -0.3),
          hand: Hand.flat,
          fingers: V(0, 1, 0.1),
        ),
      ),
    );
  }, frames: 1),
  'stomach-vacuum': Picture(
    Eye(40, 8),
    (s) => s.man(stand(onHip.mirrored)),
    frames: 1,
  ),
  'svend-press': Picture(Eye(42, 8), (s) {
    final at = s.pick(17.0, 38.0, 55.0);
    final f = s.man(
      stand(
        Arm.chest(
          V(5, at, 26),
          elbow: const V(1, -0.2, -0.3),
          hand: Hand.flat,
          fingers: V.front,
        ),
      ),
    );
    s
      ..disc(f.chest(1.4, at + 9, 26), f.chestRight, r: 11, thick: 2.4)
      ..disc(f.chest(-1.4, at + 9, 26), f.chestRight, r: 11, thick: 2.4);
  }),
  'plate-pinch': Picture(Eye(32, 8), (s) {
    final f = s.man(stand(const Arm.reach(V(5, 3, -64), bar: V.front)));
    for (final h in [f.rightFist, f.leftFist]) {
      s
        ..disc(h + const V(-1.4, 0, -14), V.right, r: 14, thick: 2.6)
        ..disc(h + const V(1.4, 0, -14), V.right, r: 14, thick: 2.6);
    }
  }, frames: 1),
  'belt-squat': Picture(Eye(38, 9), (s) {
    s
      ..bench(const V(34, 0, 30), length: 84)
      ..bench(const V(-34, 0, 30), length: 84);
    final d = s.pick(2.0, 24.0, 48.0);
    final f = s.man(
      stand(
        const Arm.chest(V(3, 30, 26), elbow: V(1, 0, -0.5)),
        left: const Arm.chest(V(-3, 32, 27), elbow: V(-1, 0, -0.5)),
        down: d,
        back: d * 0.4,
        forward: d * 0.5,
        nod: -d * 0.25,
        floor: 31,
        feet: 33,
        toes: 0.6,
      ),
    );
    final low = f.hip(0, 4, -44);
    s
      ..cable(f.hip(10, 11, 4), low + const V(0, 0, 16))
      ..cable(f.hip(-10, 11, 4), low + const V(0, 0, 16))
      ..disc(V(low.x, low.y, low.z), V.right, r: 15);
  }),
  'ball-balance': Picture(Eye(64, 10), (s) {
    s
      ..ball(const V(0, 6, 27), 27)
      ..man(
        prone(
          palm(20, 58, elbow: const V(0.4, -1, 0)),
          hips: const V(0, -2, 64),
          tilt: -4,
          nod: -14,
          rightLeg: const Leg(
            V(8, -86, 78),
            toes: V(0, -1, 0.1),
            knee: V(0, 0, -1),
          ),
        ),
      );
  }, frames: 1),
  'manual-leg-curl': Picture(Eye(66, 12), (s) {
    s.man(
      prone(
        const Arm(
          V(8, 78, 6),
          elbow: V(1, 0.4, 0),
          hand: Hand.flat,
          fingers: V(-1, 0.2, 0),
        ),
        hips: const V(0, 0, 10.5),
        tilt: 0,
        nod: 0,
        rightLeg: s.pick(
          const Leg(V(9, -85, 8), toes: V(0, -1, -0.2), knee: V(0, 0, -1)),
          const Leg(V(9, -75, 36), toes: V(0, -0.6, 0.8), knee: V(0, 0, -1)),
          const Leg(V(9, -46, 52), toes: V(0, 0, 1), knee: V(0, 0, -1)),
        ),
        leftLeg: const Leg(
          V(-9, -85, 8),
          toes: V(0, -1, -0.2),
          knee: V(0, 0, -1),
        ),
      ),
    );
  }),
  'knees-to-chest': Picture(Eye(64, 12), (s) {
    s.man(
      supine(
        const Arm(V(11, 3, 44), elbow: V(1, -0.2, -0.3), hand: Hand.relaxed),
        raise: 2,
        bend: 8,
        rightLeg: tucked(y: 22, up: 24),
      ),
    );
  }, frames: 1),

  // ---- Shoulder blades, low bars and a rope
  'scapular-push-up': Picture(Eye(62, 10), (s) {
    // The arms stay straight, only the shoulder blades move.
    final x = s.mix(1, 0);
    s.man(
      Pose(
        hips: V(0, 1, 46 + x),
        up: lean(75 - x * 2),
        front: lean(165 - x * 2),
        bend: x * 9 - 4,
        reach: x * 8.5 - 4,
        nod: -14,
        right: palm(19, 50),
        rightLeg: const Leg(
          V(9, -79, 14),
          toes: V(0, 0.45, -1),
          knee: V(0, 0, -1),
        ),
      ),
    );
  }),
  'parallette-push-up': Picture(Eye(56, 12), (s) {
    s.parallettes(y: 50);
    s.man(
      plank(
        const Arm(V(25, 50, 25), elbow: V(0.8, -1, 0), bar: V.front),
        shoulder: s.pick(84, 58, 31),
      ),
    );
  }),
  'rope-lean-back': Picture(Eye(72, 8), (s) {
    // Hand over hand down a rope, the body straight.
    const top = V(0, 34, 262), feet = V(9, 0, 50);
    s.highBar(40, half: 48);
    final a = s.pick(8.0, 38.0, 68.0) * pi / 180;
    final up = V(0, -sin(a), cos(a));
    final hips = V(0, feet.y, feet.z) + up * 86.4;
    final shoulder = hips + up * 48.5 + V(0, cos(a), sin(a)) * 4;
    final along = (top - shoulder).unit;
    final low = shoulder + along * 38, high = shoulder + along * 58;
    s
      ..man(
        Pose(
          hips: hips,
          up: up,
          front: V(0, cos(a), sin(a)),
          nod: 10,
          right: Arm(
            s.pick(low, high, low),
            elbow: const V(0.7, 0, -1),
            bar: along,
          ),
          left: Arm(
            s.pick(high, low, high),
            elbow: const V(-0.7, 0, -1),
            bar: along,
          ),
          rightLeg: Leg(
            feet,
            knee: V(0, cos(a), sin(a)),
            toes: const V(0.1, 1, 0.1),
          ),
        ),
      )
      ..solids.add(Limb(700, top, low - along * 34, 1.7, 1.7))
      ..post(const V(-40, 34, 264), const V(40, 34, 264), 7);
  }),
};
