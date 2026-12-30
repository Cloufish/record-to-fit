import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'scenes_body.dart' show palm;
import 'scenes_dumbbell.dart' show forwards, idle, onHip, sideways;
import 'solids.dart';
import 'stage.dart';

const _side = Arm.chest(
  V(27, 4, -27),
  elbow: V(1, -0.6, 0),
  hand: Hand.relaxed,
);
const _outOnFloor = Arm(
  V(-74, -44, 5),
  elbow: V(-1, 0, 0),
  hand: Hand.flat,
  fingers: V(-1, 0, 0),
);
const _straightLeft = Leg(V(-10, 86, 9), knee: V.up, toes: V(-0.1, 0.2, 1));

/// Hands folded behind the head.
const _behindHead = Arm.chest(
  V(3, -11, 56),
  elbow: V(1, 0.1, 0.1),
  hand: Hand.relaxed,
);

/// A straight leg from hips on the floor, [up] degrees from level and [out] to
/// the right.
Leg _raised(
  double up, {
  double out = 0,
  double x = 9.5,
  double z = 10.5,
  double far = 86,
  V? toes,
}) {
  final a = up * pi / 180, b = out * pi / 180;
  final d = V(cos(a) * sin(b), cos(a) * cos(b), sin(a));
  return Leg(
    V(x, 0, z) + d * far,
    knee: V(0, -sin(a), cos(a)),
    toes: toes ?? V(0, 0.3 - sin(a), 0.3 + cos(a)),
  );
}

void _wall(Stage s, double y) => s.box(V(0, y + 5, 95), const V(110, 10, 190));

/// A chair that faces the front, its seat at the height of a bench.
void _chair(Stage s, {bool back = true}) {
  s.box(const V(0, 0, 42.5), const V(44, 42, 5), edge: 1);
  for (final m in [1.0, -1.0]) {
    s
      ..post(V(19 * m, 18, 0), V(19 * m, 18, 40), 4)
      ..post(V(19 * m, -19, 0), V(19 * m, -19, back ? 92 : 40), 4);
  }
  if (back) s.box(const V(0, -19, 84), const V(42, 3, 18));
}

void _roller(Stage s, V at, [V along = V.right, double half = 24]) => s.solids
    .add(Rod(700, at - along * half, at + along * half, 7.5, edge: 0.6));

Picture _held(Eye eye, void Function(Stage) build) =>
    Picture(eye, build, frames: 1);

final stretchPictures = <String, Picture>{
  // ---- On the back
  'st-hamstring-90-90': Picture(Eye(66, 12), (s) {
    s.man(
      supine(
        const Arm(V(6, -2, 44), elbow: V(1, -0.2, -0.3), hand: Hand.relaxed),
        left: const Arm(
          V(12, -2, 40),
          elbow: V(-1, -0.2, -0.3),
          hand: Hand.relaxed,
        ),
        rightLeg: s.pick(
          const Leg(V(9, 44, 54), toes: V(0, 0.5, 1), knee: V.up),
          const Leg(V(9, 24, 86), toes: V(0, 0.2, 1), knee: V(0, -1, 1)),
          const Leg(V(9, 4, 96), toes: V(0, -0.2, 1), knee: V(0, -1, 0)),
        ),
        leftLeg: _straightLeft,
      ),
    );
  }),
  'st-hamstring-leg-up': _held(Eye(66, 12), (s) {
    s.man(
      supine(
        const Arm(V(6, -12, 56), elbow: V(1, -0.2, -0.3), hand: Hand.relaxed),
        left: const Arm(
          V(12, -12, 52),
          elbow: V(-1, -0.2, -0.3),
          hand: Hand.relaxed,
        ),
        rightLeg: const Leg(
          V(9, -8, 95),
          toes: V(0, -0.5, 1),
          knee: V(0, -1, 0),
        ),
        leftLeg: planted().mirrored,
      ),
    );
  }),
  'st-knee-across': _held(Eye(30, 30), (s) {
    // The left knee falls over to the right, the shoulders stay down.
    s.man(
      Pose(
        hips: const V(0, 0, 13),
        up: const V(0, -1, 0),
        front: const V(0.8, 0, 0.6),
        twist: -46,
        nod: 4,
        right: const Arm(V(42, 6, 16), elbow: V(1, 0, 0), hand: Hand.relaxed),
        left: _outOnFloor,
        rightLeg: const Leg(
          V(4, 86, 9),
          knee: V(1, 0, 0.4),
          toes: V(0.6, 0.2, 1),
        ),
        leftLeg: const Leg(
          V(48, 50, 9),
          knee: V(1, -0.6, 0),
          toes: V(0.8, 1, 0),
        ),
      ),
    );
  }),
  'st-ankle-on-knee': _held(Eye(56, 14), (s) {
    s.man(
      supine(
        const Arm(V(2, 4, 40), elbow: V(1, -0.2, -0.4), hand: Hand.relaxed),
        left: const Arm(
          V(-20, 0, 38),
          elbow: V(-1, -0.2, -0.4),
          hand: Hand.relaxed,
        ),
        bend: 6,
        rightLeg: const Leg(
          V(-12, 6, 56),
          knee: V(1, -0.3, 0.3),
          toes: V(-0.6, 0.7, 0.4),
        ),
        leftLeg: const Leg(
          V(-10, 36, 46),
          knee: V(0, -0.5, 1),
          toes: V(0, 0.8, 0.6),
        ),
      ),
    );
  }),
  'st-knee-to-chest': _held(Eye(64, 12), (s) {
    s.man(
      supine(
        const Arm(V(7, 0, 42), elbow: V(1, -0.2, -0.4), hand: Hand.relaxed),
        left: const Arm(
          V(13, 0, 38),
          elbow: V(-1, -0.2, -0.4),
          hand: Hand.relaxed,
        ),
        rightLeg: const Leg(
          V(9, 22, 36),
          knee: V(0, -1, 0.8),
          toes: V(0, 0.9, 0.4),
        ),
        leftLeg: _straightLeft,
      ),
    );
  }),
  'st-leg-cross-windmill': Picture(Eye(22, 32), (s) {
    const out = Arm(
      V(74, -46, 5),
      elbow: V(1, 0, 0),
      hand: Hand.flat,
      fingers: V(1, 0, 0),
    );
    final x = s.pick(0.0, 0.5, 1.0);
    s.man(
      Pose(
        hips: V(0, 0, 10.5 + 3 * x),
        up: const V(0, -1, 0),
        front: V(-sin(x * 1.1), 0, cos(x * 1.1)),
        twist: 63 * x,
        right: out,
        rightLeg: s.pick(
          _raised(0),
          const Leg(V(-6, 10, 94), toes: V(0, 0, 1), knee: V(0, -1, 0)),
          const Leg(V(-74, 14, 10), toes: V(-0.4, 0, 0.8), knee: V(0, -1, 0.2)),
        ),
        leftLeg: _straightLeft,
      ),
    );
  }),
  'st-leg-across-belt': _held(Eye(24, 28), (s) {
    const foot = V(-64, 26, 34);
    final f = s.man(
      Pose(
        hips: const V(0, 0, 12),
        up: const V(0, -1, 0),
        front: const V(-0.55, 0, 0.83),
        twist: 32,
        nod: 6,
        right: const Arm(
          V(74, -44, 5),
          elbow: V(1, 0, 0),
          hand: Hand.flat,
          fingers: V(1, 0, 0),
        ),
        left: const Arm(V(-46, -22, 38), elbow: V(-1, -0.4, -0.2)),
        rightLeg: const Leg(
          foot,
          toes: V(-0.5, -0.2, 0.9),
          knee: V(0, -1, 0.4),
        ),
        leftLeg: _straightLeft,
      ),
    );
    s.band([f.leftFist, foot + const V(-8, -1, 6)]);
  }),
  'st-leg-out-belt': _held(Eye(10, 34), (s) {
    const foot = V(62, 50, 26);
    final f = s.man(
      supine(
        const Arm(V(40, -4, 26), elbow: V(1, -0.6, -0.2)),
        left: _outOnFloor,
        rightLeg: const Leg(foot, toes: V(0.4, 0.1, 1), knee: V.up),
        leftLeg: _straightLeft,
      ),
    );
    s.band([f.rightFist, foot + const V(6, 4, 8)]);
  }),
  'st-bench-quad': _held(Eye(52, 18), (s) {
    s.bench(const V(0, -40, 45), length: 124);
    s.man(
      supine(
        const Arm(V(24, -2, 28), elbow: V(1, -0.4, -0.4), hand: Hand.relaxed),
        left: const Arm.chest(
          V(-6, 13, 8),
          elbow: V(-1, 0.2, 0),
          hand: Hand.relaxed,
        ),
        on: 45,
        rightLeg: const Leg(
          V(22, 2, 20),
          knee: V(0.3, 1, -0.7),
          toes: V(0, -0.8, 0.2),
        ),
        leftLeg: const Leg(V(-9, 40, 52), knee: V(0, 0, 1), toes: V(0, 1, 0)),
      ),
    );
  }),

  // ---- On the front, or on hands and knees
  'st-half-locust': _held(Eye(62, 14), (s) {
    s.man(
      prone(
        const Arm(V(12, -18, 48), elbow: V(0.6, -1, -0.4), hand: Hand.relaxed),
        left: const Arm(
          V(-18, 6, 5),
          elbow: V(-1, -0.6, 0),
          hand: Hand.flat,
          fingers: V(0.6, -1, 0),
        ),
        hips: const V(0, 0, 10.5),
        tilt: 6,
        bend: -16,
        nod: -16,
        rightLeg: const Leg(
          V(10, -32, 50),
          knee: V(0, -0.2, -1),
          toes: V(0, 0.9, 0.5),
        ),
        leftLeg: const Leg(
          V(-9, -85, 8),
          knee: V(0, 0, -1),
          toes: V(0, -1, -0.2),
        ),
      ),
    );
  }),
  'st-prone-quad-belt': _held(Eye(62, 14), (s) {
    const foot = V(9, -34, 54);
    final f = s.man(
      prone(
        const Arm.chest(V(12, -16, 50), elbow: V(0.6, -0.6, 1)),
        left: const Arm.chest(V(-8, -16, 50), elbow: V(-0.6, -0.6, 1)),
        hips: const V(0, 0, 11),
        tilt: 2,
        bend: -4,
        nod: -6,
        rightLeg: const Leg(foot, knee: V(0, -0.2, -1), toes: V(0, 0.6, 0.8)),
        leftLeg: const Leg(
          V(-9, -85, 8),
          knee: V(0, 0, -1),
          toes: V(0, -1, -0.2),
        ),
      ),
    );
    s.band([f.mid, foot + const V(0, 7, 9)]);
  }),
  'st-all-fours-quad': _held(Eye(66, 10), (s) {
    s.man(
      Pose(
        hips: const V(0, 0, 50),
        up: lean(80),
        front: lean(170),
        nod: -12,
        bend: -4,
        right: const Arm(
          V(12, -16, 74),
          elbow: V(0.5, -1, -0.3),
          hand: Hand.relaxed,
        ),
        left: palm(18, 50).mirrored,
        rightLeg: const Leg(
          V(10, -30, 76),
          knee: V(0, -0.6, -1),
          toes: V(0, 0.8, 0.6),
        ),
        leftLeg: const Leg(
          V(-11, -42, 5),
          toes: V(0, -1, -0.05),
          knee: V(0, 0.4, -1),
        ),
      ),
    );
  }),
  'st-hip-circle-kneeling': Picture(Eye(24, 20), (s) {
    s.man(
      Pose(
        hips: const V(0, 0, 50),
        up: lean(80),
        front: lean(170),
        nod: -12,
        right: palm(18, 50),
        rightLeg: s.pick(
          const Leg(V(12, -26, 22), toes: V(0, -1, -0.3), knee: V(0, 1, -0.6)),
          const Leg(V(50, -28, 44), toes: V(0.3, -1, 0), knee: V(1, 0.6, 0)),
          const Leg(
            V(20, -72, 52),
            toes: V(0, -1, 0.4),
            knee: V(0.3, -0.4, -1),
          ),
        ),
        leftLeg: const Leg(
          V(-11, -42, 5),
          toes: V(0, -1, -0.05),
          knee: V(0, 0.4, -1),
        ),
      ),
    );
  }),
  'st-groiners': Picture(Eye(54, 12), (s) {
    s.man(
      s.pick(
        plank(palm(18, 50), shoulder: 61),
        Pose(
          hips: const V(0, -14, 72),
          up: lean(104),
          front: lean(194),
          right: palm(18, 50),
          nod: -26,
          rightLeg: const Leg(
            V(16, -46, 20),
            toes: V(0, 0.8, -0.8),
            knee: V(0.2, 1, 0),
          ),
        ),
        Pose(
          hips: const V(0, -2, 38),
          up: lean(62),
          front: lean(152),
          right: palm(18, 48),
          nod: -30,
          rightLeg: const Leg(
            V(31, 38, ankleHeight),
            toes: V(0.3, 1, 0),
            knee: V(0.7, 0.4, 1),
          ),
        ),
      ),
    );
  }),
  'st-kneeling-forearm': _held(Eye(60, 10), (s) {
    s.man(
      Pose(
        hips: const V(0, -20, 42),
        up: lean(68),
        front: lean(158),
        nod: -16,
        right: const Arm(
          V(18, 24, 5),
          elbow: V(0.2, 1, 0),
          hand: Hand.flat,
          fingers: V(0, -1, 0),
        ),
        rightLeg: const Leg(
          V(13, -52, 5),
          toes: V(0, -1, -0.05),
          knee: V(0, 1, 0),
        ),
      ),
    );
  }),
  'st-camel': _held(Eye(66, 8), (s) {
    s.man(
      Pose(
        hips: const V(0, 8, 50),
        up: lean(-30),
        front: lean(60),
        bend: -30,
        nod: -34,
        right: const Arm(
          V(15, -44, 14),
          elbow: V(0.6, -0.4, 1),
          hand: Hand.relaxed,
        ),
        rightLeg: const Leg(
          V(12, -40, 5),
          toes: V(0, -1, -0.05),
          knee: V(0, 1, 0),
        ),
      ),
    );
  }),
  'st-runners': _held(Eye(64, 10), (s) {
    s.man(
      Pose(
        hips: const V(0, 0, 38),
        up: lean(62),
        front: lean(152),
        nod: -30,
        right: palm(27, 44, elbow: const V(0.6, -1, 0)),
        left: palm(27, 44, elbow: const V(0.6, -1, 0)).mirrored,
        rightLeg: const Leg(V(9, 42, ankleHeight), knee: V(0.1, 0.4, 1)),
        leftLeg: const Leg(
          V(-9, -78, 14),
          knee: V(0, 0.2, -1),
          toes: V(0, 0.5, -1),
        ),
      ),
    );
  }),

  // ---- Sitting on the floor
  'st-butterfly-curl': Picture(Eye(28, 16), (s) {
    s.man(
      floorSit(
        _behindHead,
        forward: s.pick(-2, 16, 30),
        bend: s.pick(0, 22, 44),
        nod: s.pick(-4, 10, 18),
        rightLeg: const Leg(
          V(4, 34, 9),
          knee: V(1, 0, 0.35),
          toes: V(0.3, 0.8, 0.3),
        ),
      ),
    );
  }),
  'st-seated-side-reach': _held(Eye(18, 12), (s) {
    s.man(
      floorSit(
        const Arm.chest(V(5, -10, 55), elbow: V(0.6, 0, 1), hand: Hand.relaxed),
        left: const Arm(
          V(-46, 4, 5),
          elbow: V(-1, -0.4, 0.2),
          hand: Hand.flat,
          fingers: V(-1, 0.4, 0),
        ),
        side: -26,
        rightLeg: const Leg(
          V(4, 34, 9),
          knee: V(1, 0, 0.35),
          toes: V(0.3, 0.8, 0.3),
        ),
      ),
    );
  }),
  'st-chin-to-chest': _held(Eye(56, 10), (s) {
    s.man(
      floorSit(
        const Arm.chest(
          V(4, -6, 58),
          elbow: V(0.4, 1, 0.1),
          hand: Hand.relaxed,
        ),
        bend: 14,
        nod: 34,
        rightLeg: const Leg(
          V(-14, 30, 9),
          knee: V(1, 0.3, 0.3),
          toes: V(-0.8, 0.5, 0),
        ),
        leftLeg: const Leg(
          V(16, 40, 9),
          knee: V(-1, 0.3, 0.3),
          toes: V(0.8, 0.5, 0),
        ),
      ),
    );
  }),
  'st-seated-twist': _held(Eye(10, 14), (s) {
    s.man(
      floorSit(
        const Arm(
          V(32, -26, 6),
          elbow: V(1, -0.3, 0),
          hand: Hand.flat,
          fingers: V(0.6, -1, 0),
        ),
        left: const Arm(
          V(12, 24, 44),
          elbow: V(0, 0.4, -1),
          hand: Hand.relaxed,
        ),
        twist: 46,
        rightLeg: const Leg(
          V(-20, 40, 9),
          knee: V(0.2, 0.2, 1),
          toes: V(-0.2, 1, 0),
        ),
        leftLeg: _straightLeft,
      ),
    );
  }),
  for (final (name, bent) in [
    ('st-seated-calf-belt', true),
    ('st-seated-hamstring-belt', false),
  ])
    name: _held(Eye(62, 12), (s) {
      final f = s.man(
        floorSit(
          const Arm(V(12, 44, 44), elbow: V(0.8, -1, -0.4)),
          left: const Arm(V(4, 44, 44), elbow: V(-0.8, -1, -0.4)),
          forward: 12,
          bend: 6,
          rightLeg: const Leg(V(9, 86, 9), knee: V.up, toes: V(0, -0.25, 1)),
          leftLeg: bent
              ? const Leg(V(-14, 46, ankleHeight), knee: V(-0.1, 0.2, 1))
              : null,
        ),
      );
      s.band([f.mid, const V(9, 88, 22)]);
    }),
  'st-straddle': _held(Eye(24, 20), (s) {
    s.man(
      floorSit(
        const Arm(
          V(14, 66, 5),
          elbow: V(1, -0.2, 0.2),
          hand: Hand.flat,
          fingers: V.front,
        ),
        forward: 34,
        bend: 18,
        nod: -8,
        rightLeg: const Leg(V(62, 60, 9), knee: V.up, toes: V(0.3, 0.3, 1)),
      ),
    );
  }),
  'st-thigh-hug': _held(Eye(66, 12), (s) {
    s.man(
      floorSit(
        const Arm(V(3, 34, 14), elbow: V(1, 0, -0.5), hand: Hand.relaxed),
        forward: 38,
        bend: 34,
        nod: 8,
        rightLeg: const Leg(V(7, 78, 9), knee: V.up, toes: V(0, 0.2, 1)),
      ),
    );
  }),
  'st-squat-hug-ball': _held(Eye(44, 12), (s) {
    s
      ..ball(const V(0, 34, 27), 27)
      ..man(
        stand(
          const Arm(V(8, 58, 42), elbow: V(1, 0, 0), hand: Hand.relaxed),
          down: 66,
          back: 18,
          forward: 24,
          nod: -8,
          rightLeg: const Leg(
            V(36, 26, ankleHeight),
            toes: V(0.5, 1, 0),
            knee: V(0.8, 0.8, 0.6),
          ),
        ),
      );
  }),

  // ---- With a ball
  'st-chest-on-ball': _held(Eye(34, 14), (s) {
    s
      ..ball(const V(46, 50, 25), 25)
      ..man(
        Pose(
          hips: const V(0, 0, 48),
          up: lean(100),
          front: lean(190),
          nod: -8,
          twist: -6,
          right: const Arm(
            V(56, 74, 50),
            elbow: V(1, -0.2, -0.3),
            hand: Hand.flat,
            fingers: V(0, 1, 0),
          ),
          left: palm(18, 52).mirrored,
          rightLeg: const Leg(
            V(12, -42, 5),
            toes: V(0, -1, -0.05),
            knee: V(0, 0.4, -1),
          ),
        ),
      );
  }),
  'st-ball-pyramid': _held(Eye(64, 10), (s) {
    s
      ..ball(const V(0, 0, 32), 32)
      ..man(
        Pose(
          hips: const V(0, -8, 74),
          up: lean(116),
          front: lean(206),
          bend: 22,
          nod: 6,
          right: palm(19, 56, elbow: const V(0.6, -0.6, 0)),
          rightLeg: const Leg(
            V(12, -58, 13),
            toes: V(0, 0.8, -0.6),
            knee: V(0, 0.2, -1),
          ),
        ),
      );
  }),

  // ---- On the side
  'st-side-quad': _held(Eye(12, 16), (s) {
    s.man(
      onSide(
        const Arm(V(14, -30, 34), elbow: V(0.4, -1, 0), hand: Hand.relaxed),
        left: const Arm(
          V(-94, 14, 5),
          elbow: V(0, 1, 0),
          hand: Hand.flat,
          fingers: V(-1, 0.3, 0),
        ),
        rightLeg: const Leg(
          V(22, -34, 30),
          knee: V(1, 0.4, 0),
          toes: V(-0.8, -0.4, 0),
        ),
        leftLeg: const Leg(
          V(46, 22, 8),
          knee: V(0.2, 1, 0),
          toes: V(0.8, 0.6, 0),
        ),
      ),
    );
  }),
  'st-side-quad-belt': _held(Eye(12, 16), (s) {
    const foot = V(38, -38, 30);
    final f = s.man(
      onSide(
        const Arm.chest(V(12, -8, 60), elbow: V(1, 0.2, 0.6)),
        left: const Arm(
          V(-94, 14, 5),
          elbow: V(0, 1, 0),
          hand: Hand.flat,
          fingers: V(-1, 0.3, 0),
        ),
        rightLeg: const Leg(foot, knee: V(1, 0.4, 0), toes: V(-0.4, -0.8, 0)),
        leftLeg: const Leg(V(84, 0, 8), toes: V(0.5, 1, 0)),
      ),
    );
    s.band([f.rightFist, foot + const V(-6, -8, 4)]);
  }),
  'st-side-floor': _held(Eye(10, 18), (s) {
    s.man(
      onSide(
        const Arm(V(-110, 4, 26), elbow: V(0.4, 0.4, 1), hand: Hand.relaxed),
        left: const Arm(V(-84, 22, 12), elbow: V(0, 1, 0), hand: Hand.relaxed),
        rightLeg: const Leg(V(84, -12, 8), toes: V(0.5, 1, 0)),
        leftLeg: const Leg(
          V(40, 34, 8),
          knee: V(0.2, 1, 0),
          toes: V(0.8, 0.6, 0),
        ),
      ),
    );
  }),
  'st-side-groin': _held(Eye(10, 16), (s) {
    s.man(
      onSide(
        const Arm(V(4, 12, 74), elbow: V(-0.4, -1, 0), hand: Hand.relaxed),
        left: const Arm(V(-68, 16, 16), elbow: V(0, 1, 0), hand: Hand.relaxed),
        rightLeg: const Leg(
          V(34, 12, 98),
          knee: V(-1, 0.4, 0),
          toes: V(0.4, 0.8, 0.4),
        ),
        leftLeg: const Leg(
          V(40, 34, 8),
          knee: V(0.2, 1, 0),
          toes: V(0.8, 0.6, 0),
        ),
      ),
    );
  }),

  // ---- Standing
  'st-side-leg-swing': Picture(Eye(14, 8), (s) {
    s
      ..post(const V(-46, 0, 0), const V(-46, 0, 104))
      ..post(const V(-46, -24, 3), const V(-46, 24, 3))
      ..post(const V(-46, -24, 104), const V(-46, 24, 104));
    s.man(
      stand(
        onHip.mirrored,
        left: const Arm(V(-46, 6, 107), elbow: V(-0.4, -1, 0)),
        rightLeg: s.pick(
          const Leg(V(-14, 16, 12), toes: V(0, 1, 0)),
          const Leg(V(34, 0, 16), toes: V(0.2, 1, 0)),
          const Leg(V(68, 0, 34), toes: V(0.2, 1, 0.1)),
        ),
        leftLeg: const Leg(V(-6, 0, ankleHeight)),
      ),
    );
  }),
  'st-standing-hip-circle': Picture(Eye(22, 8), (s) {
    s
      ..post(const V(-46, 0, 0), const V(-46, 0, 104))
      ..post(const V(-46, -24, 3), const V(-46, 24, 3))
      ..post(const V(-46, -24, 104), const V(-46, 24, 104));
    s.man(
      stand(
        onHip.mirrored,
        left: const Arm(V(-46, 6, 107), elbow: V(-0.4, -1, 0)),
        rightLeg: s.pick(
          const Leg(V(9, 42, 52), toes: V(0, 1, -0.3)),
          const Leg(
            V(50, 12, 52),
            toes: V(0.6, 0.8, -0.3),
            knee: V(1, 0.3, 0.6),
          ),
          const Leg(V(22, -42, 48), toes: V(0.2, 0, -1), knee: V(0.4, 1, 0)),
        ),
        leftLeg: const Leg(V(-6, 0, ankleHeight)),
      ),
    );
  }),
  'st-calf-wall': _held(Eye(66, 9), (s) {
    _wall(s, 62);
    s.man(
      stand(
        const Arm(
          V(17, 56, 152),
          elbow: V(0.2, 0.3, -1),
          hand: Hand.flat,
          fingers: V.up,
        ),
        forward: 22,
        back: 4,
        down: 6,
        nod: -6,
        rightLeg: const Leg(V(9, -36, ankleHeight)),
      ),
    );
  }),
  'st-calf-step': _held(Eye(60, 9), (s) {
    s.box(const V(8, 66, 8), const V(44, 34, 16));
    s.man(
      stand(
        const Arm(V(10, 56, 45), elbow: V(1, -0.2, 0), hand: Hand.relaxed),
        left: const Arm(
          V(-14, 16, 62),
          elbow: V(-1, -0.6, 0),
          hand: Hand.flat,
          fingers: V(0.3, 1, -0.4),
        ),
        down: 20,
        back: 20,
        forward: 58,
        nod: -14,
        rightLeg: const Leg(V(9, 51, 26), toes: V(0, 0.4, 1), knee: V.up),
        leftLeg: const Leg(V(-10, 0, ankleHeight)),
      ),
    );
  }),
  'st-hip-flexor-standing': _held(Eye(66, 9), (s) {
    s.man(
      stand(
        onHip.mirrored,
        down: 12,
        back: -4,
        rightLeg: const Leg(V(9, -36, 16), toes: V(0, 1, -0.8)),
        leftLeg: const Leg(V(-9, 26, ankleHeight)),
      ),
    );
  }),
  'st-soleus': _held(Eye(66, 9), (s) {
    s.man(
      stand(
        onHip.mirrored,
        down: 17,
        back: 4,
        forward: 4,
        rightLeg: const Leg(V(9, -16, ankleHeight)),
        leftLeg: const Leg(V(-9, 20, ankleHeight)),
      ),
    );
  }),
  'st-lateral': _held(Eye(12, 8), (s) {
    s.man(
      stand(
        onHip.mirrored,
        left: const Arm.chest(
          V(-5, -10, 55),
          elbow: V(-0.6, 0, 1),
          hand: Hand.relaxed,
        ),
        side: 28,
        feet: 22,
        down: 5,
      ),
    );
  }),
  'st-overhead': _held(Eye(24, 8), (s) {
    s.man(
      stand(
        const Arm.chest(
          V(2, 0, 94),
          elbow: V(1, 0, 0),
          hand: Hand.flat,
          fingers: V(-1, 0, 0.1),
        ),
        nod: -4,
      ),
    );
  }),
  'st-upward': _held(Eye(30, 8), (s) {
    s.man(
      stand(
        const Arm.chest(
          V(2.5, -4, 93),
          elbow: V(1, 0, 0),
          hand: Hand.flat,
          fingers: V(0, -0.1, 1),
        ),
      ),
    );
  }),
  'st-upper-back': _held(Eye(52, 8), (s) {
    s.man(
      stand(
        const Arm.chest(V(3, 60, 24), elbow: V(1, 0, 0.3), hand: Hand.relaxed),
        bend: 24,
        forward: 4,
        nod: 14,
      ),
    );
  }),
  'st-standing-twist': Picture(Eye(10, 8), (s) {
    s.man(stand(onHip.mirrored, twist: s.pick(48, 0, -48), feet: 18));
  }),
  'st-elbows-back': _held(Eye(210, 8), (s) {
    s.man(
      stand(
        const Arm.chest(
          V(9, -13, 0),
          elbow: V(0.7, -1, 0.1),
          hand: Hand.flat,
          fingers: V(-0.1, 0, -1),
        ),
        nod: -4,
      ),
    );
  }),
  'st-biceps-behind': _held(Eye(120, 8), (s) {
    s.man(
      stand(
        const Arm.reach(
          V(-15, -46, -36),
          elbow: V(1, 0, 0),
          hand: Hand.relaxed,
        ),
        forward: 4,
      ),
    );
  }),
  'st-cross-body': _held(Eye(12, 8), (s) {
    s.man(
      stand(
        const Arm.chest(
          V(-34, 24, 32),
          elbow: V(0.3, 1, -0.4),
          hand: Hand.relaxed,
        ),
        left: const Arm.chest(
          V(-4, 28, 28),
          elbow: V(-0.6, 0.4, -1),
          hand: Hand.relaxed,
        ),
      ),
    );
  }),
  'st-triceps': _held(Eye(20, 8), (s) {
    s.man(
      stand(
        const Arm.chest(V(6, -15, 42), elbow: V(0.2, 0, 1), hand: Hand.relaxed),
        left: const Arm.chest(
          V(8, -5, 68),
          elbow: V(-0.6, 0, 1),
          hand: Hand.relaxed,
        ),
      ),
    );
  }),
  'st-wrist-pull': _held(Eye(10, 8), (s) {
    s.man(
      stand(
        const Arm.chest(
          V(24, 36, 26),
          elbow: V(1, 0, -1),
          hand: Hand.fist,
          bar: V.up,
        ),
        left: const Arm.chest(
          V(34, 38, 28),
          elbow: V(-0.2, 1, -0.6),
          hand: Hand.relaxed,
        ),
      ),
    );
  }),
  'st-side-neck': _held(Eye(8, 8), (s) {
    s.man(
      stand(
        const Arm.chest(V(8, 0, 70), elbow: V(1, 0, 0.6), hand: Hand.relaxed),
        left: idle,
        ear: 30,
      ),
    );
  }),
  'st-wall-arm': _held(Eye(74, 9), (s) {
    _wall(s, 46);
    s.man(
      stand(
        const Arm(
          V(20, 40, 184),
          elbow: V(0.4, 0.4, 1),
          hand: Hand.flat,
          fingers: V.up,
        ),
        left: idle,
        forward: 12,
        back: 4,
        feet: 12,
      ),
    );
  }),
  'st-elevated-quad': _held(Eye(64, 9), (s) {
    s.bench(const V(0, -78, 45), along: V.right, length: 90);
    s.man(
      stand(
        onHip.mirrored,
        down: 6,
        rightLeg: const Leg(
          V(9, -52, 55),
          knee: V(0, 1, -0.8),
          toes: V(0, -1, -0.2),
        ),
        leftLeg: const Leg(V(-9, 0, ankleHeight)),
      ),
    );
  }),
  'st-standing-belt': _held(Eye(62, 9), (s) {
    final f = s.man(
      stand(
        const Arm(V(12, 42, 70), elbow: V(0.8, -1, 0)),
        left: const Arm(V(4, 42, 70), elbow: V(-0.8, -1, 0)),
        down: 16,
        back: 20,
        forward: 38,
        nod: -10,
        rightLeg: const Leg(V(9, 34, 10), toes: V(0, 0.7, 0.8), knee: V.up),
        leftLeg: const Leg(V(-10, -6, ankleHeight)),
      ),
    );
    s.band([f.mid, const V(9, 48, 18)]);
  }),
  'st-one-hand-hang': _held(Eye(30, 7), (s) {
    s.highBar(206, half: 50);
    s.man(
      stand(
        const Arm(V(14, 0, 206), elbow: V(1, 0, 0)),
        left: idle,
        down: 4,
        side: -8,
        back: 2,
      ),
    );
  }),
  'st-arm-swing-up': Picture(Eye(56, 8), (s) {
    s.man(
      stand(
        Arm.reach(
          forwards(s.pick(8, 92, 172)) * 63,
          elbow: const V(1, -0.2, 0),
          hand: Hand.relaxed,
        ),
        feet: 15,
      ),
    );
  }),
  'st-arm-swing-out': Picture(Eye(30, 12), (s) {
    s.man(
      stand(
        Arm.reach(
          s.pick(const V(-15, 60, 0), const V(44, 44, 0), const V(60, -18, 0)),
          elbow: const V(0.4, -0.2, -1),
          hand: Hand.relaxed,
        ),
        feet: 15,
      ),
    );
  }),
  'st-elbow-circles': Picture(Eye(26, 8), (s) {
    s.man(
      stand(
        Arm.chest(
          const V(19, 6, 37),
          elbow: s.pick(
            const V(0.5, 1, 0),
            const V(1, 0.2, 1),
            const V(1, -0.6, -0.4),
          ),
          hand: Hand.relaxed,
        ),
        feet: 15,
      ),
    );
  }),
  'st-shoulder-raise': Picture(Eye(20, 8), (s) {
    s.man(stand(_sideUp(s.pick(0, 3, 6)), shrug: s.pick(0, 3, 6)));
  }),
  'st-shoulder-circles': Picture(Eye(62, 8), (s) {
    s.man(
      stand(
        Arm.reach(
          V(8, s.pick(8, 0, -8), -63),
          elbow: const V(0.8, -1, 0),
          hand: Hand.relaxed,
        ),
        shrug: s.pick(0, 6, 1),
      ),
    );
  }),
  'st-wrist-circles': Picture(Eye(26, 9), (s) {
    s.man(
      stand(
        Arm.reach(
          sideways(90) * 62,
          elbow: const V(0, -1, -0.4),
          bar: V.front,
          cock: s.pick(-55, 0, 55),
        ),
        feet: 15,
      ),
    );
  }),
  'st-pelvic-tilt': Picture(Eye(82, 8), (s) {
    s.man(
      stand(
        onHip.mirrored,
        down: 7,
        back: s.pick(5, 0, -5),
        forward: s.pick(16, 0, -12),
        bend: s.pick(-14, 0, 14),
        feet: 14,
      ),
    );
  }),
  'st-sit-squat': Picture(Eye(56, 9), (s) {
    s.man(
      stand(
        Arm.reach(
          forwards(s.pick(20, 60, 88)) * 62,
          elbow: const V(1, -0.2, 0),
          hand: Hand.relaxed,
        ),
        down: s.pick(1, 17, 34),
        back: s.pick(0, 14, 26),
        forward: s.pick(0, 18, 32),
        nod: -10,
        feet: 16,
      ),
    );
  }),
  for (final (name, behind) in [
    ('st-stick-over', false),
    ('st-stick-behind', true),
  ])
    name: Picture(Eye(behind ? 60 : 40, 8), (s) {
      final f = s.man(
        stand(
          Arm.reach(
            behind
                ? s.pick(
                    const V(24, -14, -58),
                    const V(26, -48, -32),
                    const V(28, -56, -2),
                  )
                : s.pick(
                    const V(24, 20, -56),
                    const V(26, 54, 18),
                    const V(28, -16, 54),
                  ),
            elbow: const V(1, 0, 0),
          ),
          feet: 9,
        ),
      );
      s.rod(f.rightFist + V.right * 16, f.leftFist - V.right * 16, 1.6);
    }),

  // ---- On a chair
  'st-chair-side-bend': _held(Eye(16, 9), (s) {
    _chair(s);
    s.man(
      sit(
        const Arm.reach(V(-34, 0, 54), elbow: V(1, 0, 0.3), hand: Hand.relaxed),
        left: const Arm(V(-22, 2, 46), elbow: V(-1, -0.4, 0), bar: V.front),
        side: -26,
        feet: 13,
      ),
    );
  }),
  'st-chair-twist': Picture(Eye(20, 10), (s) {
    _chair(s, back: false);
    s.man(
      sit(
        _behindHead,
        twist: s.pick(0, 44, 40),
        forward: s.pick(0, 0, 34),
        bend: s.pick(0, 0, 26),
        nod: 8,
        feet: 22,
      ),
    );
  }),
  'st-chair-leg': Picture(Eye(34, 10), (s) {
    _chair(s);
    s.man(
      sit(
        const Arm(V(22, 2, 46), elbow: V(1, -0.6, 0), bar: V.front),
        feet: 13,
        rightLeg: s.pick<Leg?>(
          null,
          const Leg(V(11, 82, 52), toes: V(0, 0.1, 1), knee: V.up),
          const Leg(V(48, 70, 52), toes: V(0.1, 0.1, 1), knee: V.up),
        ),
        leftLeg: const Leg(V(-13, 40, ankleHeight), knee: V(-0.1, 0.6, 1)),
      ),
    );
  }),

  // ---- Foam roller
  'roll-calves': Picture(Eye(62, 12), (s) {
    _roller(s, V(0, s.pick(76, 64, 52), 7.5));
    s.man(
      floorSit(
        const Arm(
          V(24, -28, 6),
          elbow: V(0.4, -1, 0),
          hand: Hand.flat,
          fingers: V(0.3, -1, 0),
        ),
        z: 18,
        forward: -22,
        rightLeg: const Leg(V(9, 86, 19), knee: V.up, toes: V(0.1, 0.4, 1)),
        leftLeg: const Leg(V(6, 82, 28), knee: V.up, toes: V(0.1, 0.4, 1)),
      ),
    );
  }),
  'roll-hamstrings': Picture(Eye(62, 12), (s) {
    _roller(s, V(0, s.pick(38, 28, 18), 7.5));
    s.man(
      floorSit(
        const Arm(
          V(24, -26, 6),
          elbow: V(0.4, -1, 0),
          hand: Hand.flat,
          fingers: V(0.3, -1, 0),
        ),
        z: 19,
        forward: -24,
        rightLeg: const Leg(V(9, 85, 12), knee: V.up, toes: V(0.1, 0.4, 1)),
      ),
    );
  }),
  'roll-glutes': _held(Eye(40, 14), (s) {
    _roller(s, const V(0, 0, 7.5));
    s.man(
      floorSit(
        const Arm(
          V(26, -34, 6),
          elbow: V(0.4, -1, 0),
          hand: Hand.flat,
          fingers: V(0.3, -1, 0),
        ),
        left: const Arm.chest(
          V(2, 26, -4),
          elbow: V(-1, 0, -0.3),
          hand: Hand.relaxed,
        ),
        z: 24,
        forward: -34,
        rightLeg: const Leg(
          V(-14, 36, 48),
          knee: V(1, 0.2, 0.5),
          toes: V(-0.4, 0.8, 0.6),
        ),
        leftLeg: const Leg(V(-14, 52, ankleHeight), knee: V(-0.1, 0.2, 1)),
      ),
    );
  }),
  'roll-quads': Picture(Eye(62, 12), (s) {
    _roller(s, V(0, s.pick(-14, -24, -34), 7.5));
    s.man(
      prone(
        const Arm(
          V(15, 82, 6),
          elbow: V(0.2, 1, -0.3),
          hand: Hand.flat,
          fingers: V.front,
        ),
        hips: const V(0, 0, 25),
        tilt: 12,
        nod: -16,
        rightLeg: const Leg(
          V(8, -85, 26),
          toes: V(0, -1, -0.3),
          knee: V(0, 0, -1),
        ),
      ),
    );
  }),
  'roll-adductor': _held(Eye(30, 22), (s) {
    _roller(s, const V(34, -26, 7.5), V.front, 22);
    s.man(
      prone(
        const Arm(
          V(15, 80, 6),
          elbow: V(0.2, 1, -0.3),
          hand: Hand.flat,
          fingers: V.front,
        ),
        hips: const V(0, 0, 18),
        tilt: 17,
        nod: -16,
        rightLeg: const Leg(
          V(48, -58, 16),
          toes: V(0.8, -0.4, -0.2),
          knee: V(1, 0.4, 0),
        ),
        leftLeg: const Leg(
          V(-9, -84, 12),
          toes: V(0, 0.45, -1),
          knee: V(0, 0, -1),
        ),
      ),
    );
  }),
  for (final (name, x) in [
    ('roll-it-band', (18.0, 28.0, 38.0)),
    ('roll-outer-calf', (52.0, 60.0, 68.0)),
  ])
    name: Picture(Eye(10, 14), (s) {
      _roller(s, V(s.pick(x.$1, x.$2, x.$3), 0, 7.5), V.front, 20);
      s.man(
        onSide(
          const Arm.chest(
            V(-4, 24, 6),
            elbow: V(1, 0.4, -0.3),
            hand: Hand.relaxed,
          ),
          left: const Arm(
            V(-46, 34, 6),
            elbow: V(0.2, -0.4, -1),
            hand: Hand.flat,
            fingers: V(0, 1, 0),
          ),
          hips: 6,
          side: 14,
          rightLeg: const Leg(
            V(44, 34, 9),
            knee: V(0.2, 1, 0.8),
            toes: V(0.4, 1, 0),
          ),
          leftLeg: const Leg(V(85, 0, 16), toes: V(0.4, 1, 0)),
        ),
      );
    }),
  'roll-upper-back': Picture(Eye(62, 12), (s) {
    _roller(s, V(0, s.pick(-52, -44, -36), 7.5));
    s.man(
      supine(
        const Arm.chest(
          V(-10, 13, 27),
          elbow: V(0.6, 0.3, -1),
          hand: Hand.relaxed,
        ),
        hips: 13,
        nod: 14,
        rightLeg: planted(y: 40),
      ),
    );
  }),
  'roll-lower-back': _held(Eye(62, 12), (s) {
    _roller(s, const V(0, -18, 7.5));
    s.man(
      supine(
        const Arm.chest(
          V(-10, 13, 27),
          elbow: V(0.6, 0.3, -1),
          hand: Hand.relaxed,
        ),
        hips: 15,
        raise: 12,
        nod: 14,
        rightLeg: planted(y: 40),
      ),
    );
  }),
  'roll-lats': _held(Eye(12, 18), (s) {
    _roller(s, const V(-40, 0, 7.5), V.front, 20);
    s.man(
      onSide(
        const Arm.chest(
          V(2, 24, 10),
          elbow: V(1, 0.4, -0.3),
          hand: Hand.relaxed,
        ),
        left: const Arm(V(-110, 4, 22), elbow: V(0, 1, 0), hand: Hand.relaxed),
        hips: 1,
        side: 6,
        turn: 18,
        rightLeg: const Leg(
          V(54, 30, ankleHeight),
          knee: V(0.2, 0.6, 1),
          toes: V(0.6, 1, 0),
        ),
        leftLeg: const Leg(
          V(58, 22, 8),
          knee: V(0.2, 1, 0),
          toes: V(0.8, 0.6, 0),
        ),
      ),
    );
  }),
  'roll-upper-arm': _held(Eye(10, 16), (s) {
    _roller(s, const V(-28, 6, 7.5), V.front, 20);
    s.man(
      onSide(
        const Arm.chest(
          V(2, 24, 10),
          elbow: V(1, 0.4, -0.3),
          hand: Hand.relaxed,
        ),
        left: const Arm(V(-2, 26, 16), elbow: V(-1, 0, -1), hand: Hand.relaxed),
        hips: 6,
        side: 2,
        rightLeg: const Leg(V(84, 6, 22), toes: V(0.5, 1, 0)),
        leftLeg: const Leg(V(84, 0, 8), toes: V(0.5, 1, 0)),
      ),
    );
  }),
  'roll-foot': Picture(Eye(52, 10), (s) {
    _chair(s);
    final y = s.pick(50.0, 42.0, 34.0);
    s
      ..solids.add(Rod(700, V(2, y - 1, 4), V(28, y - 1, 4), 4))
      ..man(
        sit(
          const Arm(
            V(16, 26, 67),
            elbow: V(1, -0.4, 0),
            hand: Hand.flat,
            fingers: V(-0.1, 1, -0.2),
          ),
          feet: 13,
          forward: 6,
          rightLeg: Leg(
            V(14, y - 4, 16),
            toes: const V(0.1, 1, 0),
            knee: const V(0.1, 0.6, 1),
          ),
          leftLeg: const Leg(V(-13, 40, ankleHeight), knee: V(-0.1, 0.6, 1)),
        ),
      );
  }),

  // ---- On hands, a chair or with a roller stick
  'st-dead-hang': _held(Eye(32, 7), (s) {
    s.highBar(226, half: 52);
    s.man(
      hang(
        const Arm(V(22, 0, 226), elbow: V(1, -0.2, 0)),
        bar: 226,
        rightLeg: const Leg(V(8, -8, 29), toes: V(0.1, 0.7, -1)),
      ),
    );
  }),
  'st-sphinx': _held(Eye(62, 12), (s) {
    s.man(
      prone(
        const Arm(
          V(19, 72, 5),
          elbow: V(0.1, 1, -0.6),
          hand: Hand.flat,
          fingers: V.front,
        ),
        hips: const V(0, 0, 10.5),
        tilt: 16,
        bend: -26,
        nod: -26,
        rightLeg: const Leg(
          V(9, -86, 8),
          knee: V(0, 0, -1),
          toes: V(0, -1, -0.2),
        ),
      ),
    );
  }),
  'st-scorpion': Picture(Eye(-28, 40), (s) {
    const out = Arm(
      V(74, 46, 5),
      elbow: V(1, 0, 0),
      hand: Hand.flat,
      fingers: V(1, 0, 0),
    );
    // The right leg goes over the back to the left side.
    final a = s.pick(0.0, 34.0, 66.0), r = a * pi / 180;
    s.man(
      Pose(
        hips: V(0, 0, 10.5 + a * 0.08),
        up: V.front,
        front: V(sin(r), 0, -cos(r)),
        twist: -a,
        nod: -6,
        right: out,
        rightLeg: s.pick(
          const Leg(V(9.5, -86, 8), knee: V(0, 0, -1), toes: V(0, -1, -0.2)),
          const Leg(V(2, -34, 76), knee: V(0.2, -1, 0), toes: V(0, 0.6, 1)),
          const Leg(V(-50, -34, 13), knee: V(0, -0.6, 1), toes: V(-1, 0.5, 0)),
        ),
        leftLeg: const Leg(
          V(-9.5, -86, 8),
          knee: V(0, 0, -1),
          toes: V(0, -1, -0.2),
        ),
      ),
    );
  }),
  'st-chair-lean': _held(Eye(58, 11), (s) {
    _chair(s);
    final p = sit(
      const Arm(V(21, -21, 80), elbow: V(1, -0.6, 0.3), bar: V.up),
      forward: 34,
      bend: -8,
      nod: -10,
    );
    s.man(placed(p, 0, const V(0, 9, 0)));
  }),
  'st-shin-stick': Picture(Eye(38, 14), (s) {
    const leg = Leg(V(12, 52, ankleHeight), knee: V(0.1, 0, 1));
    final knee = Figure(floorSit(idle, rightLeg: leg)).rightKnee;
    final down = (leg.ankle - knee).unit;
    final at = knee + down * s.mix(8, 34) + V.right.cross(down).unit * -6;
    s
      ..man(
        floorSit(
          Arm(at + V.right * 17, elbow: const V(1, -0.4, 0)),
          left: Arm(at - V.right * 17, elbow: const V(-1, -0.4, 0)),
          forward: s.mix(14, 30),
          bend: s.mix(6, 20),
          nod: 6,
          rightLeg: leg,
          leftLeg: const Leg(V(-16, 85, 9), knee: V.up, toes: V(-0.1, 0.2, 1)),
        ),
      )
      ..rod(at - V.right * 25, at + V.right * 25, 1.6)
      ..rod(at - V.right * 11, at + V.right * 11, 2.6);
  }),
  'st-neck-stick': Picture(Eye(148, 12), (s) {
    final z = s.mix(48, 39);
    final p = floorSit(
      Arm.chest(V(21, -9, z), elbow: const V(1, 0.5, -0.4)),
      nod: s.mix(12, 6),
      rightLeg: const Leg(
        V(-10, 34, 9),
        knee: V(1, 0.2, 0.3),
        toes: V(-0.8, 0.5, 0),
      ),
      leftLeg: const Leg(
        V(12, 44, 9),
        knee: V(-1, 0.2, 0.3),
        toes: V(0.8, 0.5, 0),
      ),
    );
    final f = s.man(p);
    s
      ..rod(f.chest(-29, -9, z), f.chest(29, -9, z), 1.6)
      ..rod(f.chest(-13, -9, z), f.chest(13, -9, z), 2.6);
  }),
};

Arm _sideUp(double up) =>
    Arm.chest(_side.grip + V(0, 0, up), elbow: _side.elbow, hand: Hand.relaxed);
