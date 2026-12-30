import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'solids.dart';
import 'stage.dart';

/// Hands beside the head with the elbows out.
const atHead = Arm.chest(
  V(9.5, -7, 57),
  elbow: V(1, 0.25, 0.1),
  hand: Hand.relaxed,
);
const crossed = Arm.chest(
  V(-10, 13, 27),
  elbow: V(0.6, 0.3, -1),
  hand: Hand.relaxed,
);

/// On the floor beside the body of someone lying on the back.
const beside = Arm(
  V(27, 4, 4),
  elbow: V(1, -0.6, 0),
  hand: Hand.flat,
  fingers: V(0.05, 1, 0),
);

const _feet = Leg(
  V(12, 44, ankleHeight),
  toes: V(0.1, 1, 0),
  knee: V(0.1, 0.2, 1),
);

/// Thighs towards the chest, lying down with the hips at height [z].
Leg tucked({double z = 10.5, double y = 22, double up = 46, double x = 7}) =>
    Leg(V(x, y, z + up), toes: const V(0, 1, 0.6), knee: const V(0, -1, 0.6));

Pose _side({double lift = 0, double legs = 0, required Arm right}) => onSide(
  right,
  left: const Arm(
    V(-44, 42, 4),
    elbow: V(0.2, 1, -0.3),
    hand: Hand.flat,
    fingers: V(-0.3, 1, 0),
  ),
  side: lift,
  rightLeg: Leg(V(76, 26 - legs * 0.4, 20 + legs), toes: const V(0.5, 1, 0)),
  leftLeg: Leg(V(74, 24 - legs * 0.4, 7 + legs), toes: const V(0.5, 1, 0)),
);

final absPictures = <String, Picture>{
  'sit-up': Picture(Eye(58, 12), (s) {
    s.man(
      supine(
        atHead,
        raise: s.pick(0, 26, 58),
        bend: s.pick(0, 26, 22),
        nod: s.pick(4, 8, 6),
        rightLeg: _feet,
      ),
    );
  }),
  'janda-sit-up': Picture(Eye(58, 12), (s) {
    s.man(
      supine(
        crossed,
        raise: s.pick(0, 26, 58),
        bend: s.pick(0, 26, 22),
        nod: s.pick(4, 10, 8),
        rightLeg: _feet,
      ),
    );
  }),
  'frog-sit-up': Picture(Eye(18, 34), (s) {
    s.man(
      supine(
        crossed,
        raise: s.pick(0, 10, 22),
        bend: s.pick(0, 24, 40),
        nod: s.pick(4, 10, 14),
        rightLeg: const Leg(
          V(4, 38, 8),
          knee: V(1, -0.2, 0.45),
          toes: V(0.2, 0.8, 0.6),
        ),
      ),
    );
  }),
  'crunch-hands-overhead': Picture(Eye(58, 12), (s) {
    s.man(
      supine(
        const Arm.chest(V(4, 0, 97), elbow: V(1, 0, 0), hand: Hand.relaxed),
        raise: s.pick(0, 6, 12),
        bend: s.pick(0, 18, 34),
        nod: s.pick(0, 4, 6),
        rightLeg: _feet,
      ),
    );
  }),
  'press-sit-up': Picture(Eye(55, 14), (s) {
    final (u, f) = s.decline();
    final raise = s.pick(0.0, 32.0, 78.0);
    final man = s.man(
      Pose(
        hips: const V(0, -4, 63),
        up: u.turned(V.right, -raise),
        front: f.turned(V.right, -raise),
        bend: s.pick(0, 10, 6),
        nod: 6,
        right: s.pick(
          const Arm.chest(V(25, 14, 27), elbow: V(1, -0.4, -0.6)),
          const Arm.chest(V(25, 34, 52), elbow: V(1, -0.2, -0.6)),
          const Arm.chest(V(25, 24, 92), elbow: V(1, 0, -0.6)),
        ),
        rightLeg: const Leg(
          V(12, 48, 38),
          toes: V(0.1, 0.8, 0.5),
          knee: V(0, 0.3, 1),
        ),
      ),
    );
    s.barbell(man.mid, plate: 13, half: 66);
  }),
  'band-sit-up': Picture(Eye(55, 14), (s) {
    final (u, f) = s.decline();
    final raise = s.pick(0.0, 32.0, 74.0);
    final man = s.man(
      Pose(
        hips: const V(0, -4, 63),
        up: u.turned(V.right, -raise),
        front: f.turned(V.right, -raise),
        bend: s.pick(0, 18, 18),
        nod: 6,
        right: const Arm.chest(
          V(17, 9, 38),
          elbow: V(0.6, 0.8, -0.8),
          bar: V.right,
        ),
        rightLeg: const Leg(
          V(12, 48, 38),
          toes: V(0.1, 0.8, 0.5),
          knee: V(0, 0.3, 1),
        ),
      ),
    );
    s
      ..band([man.rightFist, const V(12, -84, 5)])
      ..band([man.leftFist, const V(-12, -84, 5)]);
  }),
  'otis-up': Picture(Eye(58, 12), (s) {
    final f = s.man(
      supine(
        s.pick(
          const Arm.chest(V(14, 15, 27), elbow: V(1, -0.3, -0.7)),
          const Arm.chest(V(14, 40, 48), elbow: V(1, -0.3, -0.7)),
          const Arm.chest(V(14, 14, 98), elbow: V(1, 0, -0.7)),
        ),
        raise: s.pick(0, 34, 78),
        bend: s.pick(0, 20, 6),
        nod: 6,
        rightLeg: _feet,
      ),
    );
    s.disc(f.mid, f.chestFront.lerp(V.up, s.pick(0, 0.5, 0.75)), r: 14);
  }),
  'bottoms-up': Picture(Eye(66, 12), (s) {
    s.man(
      s.pick(
        supine(beside, rightLeg: straight(1, x: 6), nod: 4),
        supine(
          beside,
          rightLeg: tucked(y: 12),
          hips: 3,
          raise: -6,
          bend: 6,
          nod: 4,
        ),
        supine(
          beside,
          rightLeg: const Leg(
            V(5, -10, 109),
            toes: V(0, 0.3, 1),
            knee: V(0, -1, 0),
          ),
          hips: 13,
          raise: -20,
          bend: 16,
          nod: 4,
        ),
      ),
    );
  }),
  'butt-ups': Picture(Eye(64, 10), (s) {
    s.man(
      plank(
        const Arm(V(14, 82, 5), elbow: V(0.2, 1, -0.3)),
        shoulder: 36,
        pike: s.pick(-3, 22, 46),
        nod: s.pick(-14, 0, 10),
      ),
    );
  }),
  'cocoons': Picture(Eye(66, 12), (s) {
    s.man(
      s.pick(
        supine(
          const Arm.chest(V(16, 0, 97), elbow: V(1, 0, 0), hand: Hand.relaxed),
          rightLeg: straight(1, x: 6),
          nod: 0,
        ),
        supine(
          const Arm.chest(V(18, 54, 66), elbow: V(1, 0, 0), hand: Hand.relaxed),
          raise: 6,
          bend: 18,
          rightLeg: const Leg(
            V(7, 56, 32),
            toes: V(0, 0.8, 0.8),
            knee: V(0, 0, 1),
          ),
          nod: 6,
        ),
        supine(
          const Arm.chest(V(20, 60, 22), elbow: V(1, 0, 0), hand: Hand.relaxed),
          raise: 14,
          bend: 36,
          hips: 2,
          rightLeg: tucked(y: 26, up: 34),
          nod: 8,
        ),
      ),
    );
  }),
  'decline-reverse-crunch': Picture(Eye(64, 10), (s) {
    // The head is at the high end, where the hands hold on.
    const u = V(0, -0.93, 0.37), n = V(0, 0.37, 0.93);
    const low = V(0, 14, 32);
    s
      ..pad(low, low + u * 104, n)
      ..post(const V(0, 2, 3), const V(0, 2, 29))
      ..post(const V(0, -72, 3), const V(0, -72, 58))
      ..post(const V(-20, -72, 3), const V(20, -72, 3))
      ..post(const V(-20, 2, 3), const V(20, 2, 3));
    final lift = s.pick(0.0, 0.0, 9.0);
    final hips = low + u * 12 + n * (11 + lift);
    s.man(
      Pose(
        hips: hips,
        up: s.pick(u, u, u.turned(V.right, 9)),
        front: s.pick(n, n, n.turned(V.right, 9)),
        bend: s.pick(0, 0, 12),
        nod: 4,
        right: Arm(
          low + u * 97 + const V(14, 0, 0),
          elbow: const V(1, 0.7, 0.3),
          bar: V.front,
        ),
        rightLeg: s.pick(
          Leg(hips + const V(6, 84, 8), toes: const V(0, 0.4, 1), knee: V.up),
          Leg(
            hips + const V(6, 40, 42),
            toes: const V(0, 0.7, 1),
            knee: const V(0, -0.4, 1),
          ),
          Leg(
            hips + const V(6, 8, 50),
            toes: const V(0, 0.7, 1),
            knee: const V(0, -1, 0.6),
          ),
        ),
      ),
    );
  }),
  for (final bench in [true, false])
    'leg-pull-in${bench ? '-bench' : ''}': Picture(Eye(62, 12), (s) {
      final on = bench ? 45.0 : 0.0;
      if (bench) s.bench(const V(0, -48, 45), length: 124);
      s.man(
        supine(
          bench
              ? const Arm(V(18, -2, 44), elbow: V(1, -0.6, -0.4), bar: V.front)
              : beside,
          on: on,
          nod: 6,
          rightLeg: s.pick(
            straight(4, hips: on + 10.5, x: 6),
            Leg(
              V(6, 60, on + 32),
              toes: const V(0, 0.6, 1),
              knee: const V(0, 0, 1),
            ),
            tucked(z: on + 10.5, y: 30, up: 30),
          ),
        ),
      );
    }),
  'seated-leg-pull-in': Picture(Eye(64, 12), (s) {
    s.bench(const V(0, -24, 45), length: 100);
    s.man(
      Pose(
        hips: const V(0, 0, 55),
        up: lean(s.pick(-42, -30, -14)),
        front: lean(s.pick(48, 60, 76)),
        bend: s.pick(0, 8, 14),
        right: const Arm(V(17, -30, 46), elbow: V(0.7, -1, 0.2), bar: V.front),
        rightLeg: s.pick(
          const Leg(V(6, 86, 50), toes: V(0, 0.6, 1), knee: V.up),
          const Leg(V(6, 64, 56), toes: V(0, 0.7, 0.8), knee: V.up),
          const Leg(V(6, 34, 62), toes: V(0, 0.8, 0.5), knee: V(0, 0.2, 1)),
        ),
      ),
    );
  }),
  'tuck-crunch': Picture(Eye(58, 12), (s) {
    s.man(
      supine(
        s.pick(
          beside,
          const Arm(
            V(24, 12, 14),
            elbow: V(1, -0.6, 0),
            hand: Hand.flat,
            fingers: V(0, 1, 0.1),
          ),
          const Arm(
            V(22, 18, 24),
            elbow: V(1, -0.6, 0),
            hand: Hand.flat,
            fingers: V(0, 1, 0.2),
          ),
        ),
        raise: s.pick(0, 10, 22),
        bend: s.pick(0, 18, 34),
        nod: s.pick(4, 8, 12),
        rightLeg: const Leg(
          V(2, 42, 50),
          toes: V(0.2, 0.8, 0.8),
          knee: V(0.3, -0.2, 1),
        ),
        leftLeg: const Leg(
          V(-2, 36, 56),
          toes: V(-0.2, 0.8, 0.8),
          knee: V(-0.3, -0.2, 1),
        ),
      ),
    );
  }),
  'toe-touchers': Picture(Eye(64, 12), (s) {
    s.man(
      supine(
        s.pick(
          beside,
          const Arm(V(12, -6, 62), elbow: V(1, -0.2, 0), hand: Hand.relaxed),
          const Arm(V(8, 6, 84), elbow: V(1, -0.2, 0), hand: Hand.relaxed),
        ),
        raise: s.pick(0, 12, 30),
        bend: s.pick(0, 20, 36),
        nod: s.pick(4, 8, 8),
        rightLeg: const Leg(
          V(5, 14, 95),
          toes: V(0, 0.6, 1),
          knee: V(0, -1, 0.2),
        ),
      ),
    );
  }),
  'oblique-crunch-floor': Picture(Eye(10, 20), (s) {
    s.man(
      _side(
        lift: -s.pick(0.0, 14.0, 28.0) * -1,
        right: const Arm.chest(
          V(10, -6, 57),
          elbow: V(1, 0.3, 0.2),
          hand: Hand.relaxed,
        ),
      ),
    );
  }),
  'side-jackknife': Picture(Eye(10, 18), (s) {
    s.man(
      _side(
        lift: s.pick(0, 14, 28),
        legs: s.pick(0, 18, 38),
        right: const Arm.chest(
          V(10, -6, 57),
          elbow: V(1, 0.3, 0.2),
          hand: Hand.relaxed,
        ),
      ),
    );
  }),
  'spider-crawl': Picture(Eye(18, 34), (s) {
    final x = s.pick(1.0, 0.0, -1.0);
    const up = Leg(
      V(34, -30, 22),
      toes: V(0.9, 0.2, -0.4),
      knee: V(1, 0.6, 0.2),
    );
    s.man(
      plank(
        const Arm(
          V(30, 52, 4),
          elbow: V(1, -0.9, 0),
          hand: Hand.flat,
          fingers: V.front,
        ),
        shoulder: s.pick(34, 40, 34),
        nod: -10,
        rightLeg: x > 0 ? up : null,
        leftLeg: x < 0 ? up.mirrored : null,
      ),
    );
  }),
  'gorilla-chin': Picture(Eye(35, 6), (s) {
    s.highBar(230, half: 52);
    final pull = s.pick(0.0, 24.0, 46.0);
    s.man(
      hang(
        const Arm(V(20, 0, 230), elbow: V(0.3, 1, -0.6), bar: V(-1, 0, 0)),
        pull: pull,
        y: -s.pick(4.0, 14.0, 12.0),
        bend: s.pick(0, 8, 20),
        rightLeg: s.pick(
          const Leg(V(8, -42, 78), toes: V(0, -0.2, -1)),
          const Leg(V(8, 6, 104), toes: V(0, 0.6, -0.8)),
          const Leg(V(8, 8, 142), toes: V(0, 0.7, -0.7), knee: V(0, 1, 1)),
        ),
      ),
    );
  }),
  'hanging-pike': Picture(Eye(58, 6), (s) {
    s.highBar(230, half: 52);
    s.man(
      hang(
        const Arm(V(25, 0, 230), elbow: V(1, 0.2, -0.3)),
        pull: s.pick(0, 4, 8),
        y: -s.pick(4.0, 12.0, 24.0),
        forward: s.pick(0, -12, -34),
        bend: s.pick(0, 14, 34),
        rightLeg: s.pick(
          const Leg(V(7, 40, 78), toes: V(0, 0.5, -1), knee: V(0, 1, 0.6)),
          const Leg(V(6, 64, 142), toes: V(0, 0.9, 0.5), knee: V.up),
          const Leg(V(6, 14, 201), toes: V(0, 0, 1), knee: V(0, -0.6, 1)),
        ),
      ),
    );
  }),
  'back-curl': Picture(Eye(56, 14), (s) {
    s.man(
      prone(
        const Arm.chest(
          V(70, 4, 40),
          elbow: V(0, -0.3, -1),
          hand: Hand.flat,
          fingers: V.right,
        ),
        hips: const V(0, 0, 10.5),
        tilt: s.pick(-1, 6, 13),
        bend: -s.pick(0.0, 8.0, 18.0),
        nod: -s.pick(4.0, 12.0, 18.0),
        rightLeg: const Leg(
          V(8, -85, 8),
          toes: V(0, -1, -0.2),
          knee: V(0, 0, -1),
        ),
      ),
    );
  }),
  'plate-twist': Picture(Eye(24, 16), (s) {
    final x = s.pick(1.0, 0.0, -1.0);
    final hands = V(30 * x, 18 - 8 * x * x, s.pick(26, 44, 26));
    final f = s.man(
      Pose(
        hips: const V(0, 0, 10.5),
        up: lean(-28),
        front: lean(62),
        bend: 14,
        twist: 36 * x,
        right: Arm(
          hands + const V(11, 0, 0),
          elbow: const V(1, -0.6, -0.4),
          bar: V.front,
        ),
        left: Arm(
          hands - const V(11, 0, 0),
          elbow: const V(-1, -0.6, -0.4),
          bar: V.front,
        ),
        rightLeg: const Leg(
          V(3, 60, 26),
          toes: V(0.2, 0.8, 0.8),
          knee: V(0.4, 0, 1),
        ),
        leftLeg: const Leg(
          V(-3, 66, 30),
          toes: V(-0.2, 0.8, 0.8),
          knee: V(-0.4, 0, 1),
        ),
      ),
    );
    s.disc(f.mid, V.front.lerp(V.up, 0.3), r: 13);
  }),
  'barbell-rollout-bench': Picture(Eye(62, 12), (s) {
    s.bench(const V(0, -50, 45), length: 84, width: 34);
    final t = s.pick(0.0, 0.5, 1.0);
    final hips = V(0, -26 + 26 * t, 92 - 16 * t);
    final f = s.man(
      Pose(
        hips: hips,
        up: lean(s.pick(124, 112, 100)),
        front: lean(s.pick(214, 202, 190)),
        bend: s.pick(14, 6, 0),
        nod: -6,
        right: Arm(V(18, s.pick(18, 54, 88), 17), elbow: const V(1, 0, 0)),
        rightLeg: const Leg(
          V(10, -68, 50),
          toes: V(0, -1, -0.05),
          knee: V(0, 1, -0.6),
        ),
      ),
    );
    s.barbell(f.mid, half: 66);
  }),

  // ---- Straps
  'suspended-fallout': Picture(Eye(66, 8), (s) {
    final a = s.pick(56.0, 40.0, 24.0) * pi / 180;
    final shoulder = 14 + 134.5 * sin(a);
    final reach = s.pick(-80.0, -40.0, 0.0) * pi / 180;
    final y = -67 + 134.5 * cos(a);
    final f = s.man(
      plank(
        Arm(
          V(16, y + 63 * cos(reach), shoulder + 63 * sin(reach)),
          elbow: const V(1, -0.4, -0.4),
        ),
        shoulder: shoulder,
        y: y,
        nod: -6,
      ),
    );
    s
      ..strap(f.rightFist, const V(16, 34, 236))
      ..strap(f.leftFist, const V(-16, 34, 236));
  }),
  'suspended-reverse-crunch': Picture(Eye(66, 10), (s) {
    const hands = Arm(
      V(18, 50, 4),
      elbow: V(1, -0.6, 0),
      hand: Hand.flat,
      fingers: V.front,
    );
    const feet = 38.0;
    final leg = s.pick<Leg?>(
      null,
      const Leg(V(8, -44, 44), toes: V(0, -0.5, -1), knee: V(0, 0.4, -1)),
      const Leg(V(8, -18, 46), toes: V(0, -0.5, -1), knee: V(0, 0.8, -1)),
    );
    final p = plank(
      hands,
      shoulder: 62,
      feet: feet,
      pike: s.pick(0, 10, 18),
      nod: -4,
      rightLeg: leg,
    );
    s.man(p);
    for (final a in [p.rightLeg.ankle, p.leftLeg.ankle]) {
      s
        ..solids.add(
          Ring(400 + s.solids.length, a + const V(0, 1, 1), V.front, 6, 1.2),
        )
        ..band([a + const V(0, 1, 7), V(a.x * 1.6, -40, 236)]);
    }
  }),

  // ---- On a half ball, on low bars
  'bosu-cable-crunch': Picture(Eye(62, 13), (s) {
    // The small of the back is on the ball, the cables come from behind.
    s
      ..solids.add(
        Egg(
            500,
            const V(0, 0, 4),
            along: V.up,
            front: V.front,
            r1: 22,
            r2: 31,
            r3: 31,
          )
          ..cutAt = const V(0, 0, 4)
          ..cutTowards = -V.up,
      )
      ..solids.add(Rod(501, V.zero, V.up * 4, 32, edge: 1));
    final from = s.tower(const V(0, -128, 0), V.front, pulley: 14, height: 118);
    final raise = s.mix(10, 26);
    final f = s.man(
      Pose(
        hips: const V(0, 34, 20),
        up: lean(raise - 90),
        front: lean(raise),
        bend: s.mix(-16, 34),
        nod: s.mix(0, 10),
        right: Arm(
          V(8, s.pick(24, 44, 58), s.pick(78, 74, 68)),
          elbow: const V(1, 0, -0.3),
        ),
        rightLeg: const Leg(
          V(27, 82, ankleHeight),
          knee: V(0.3, 0.2, 1),
          toes: V(0.3, 1, 0),
        ),
      ),
    );
    for (final (fist, m) in [(f.rightFist, 1.0), (f.leftFist, -1.0)]) {
      s
        ..rod(fist - V.up * 5, fist + V.up * 5, 1.6)
        ..cable(fist, from + V(3 * m, 0, 0));
    }
  }),
  'parallette-l-sit': Picture(frames: 1, Eye(56, 13), (s) {
    s.parallettes();
    s.man(
      Pose(
        hips: const V(0, 2, 37),
        up: lean(8),
        front: lean(98),
        nod: 2,
        right: const Arm(V(25, 4, 25), elbow: V(0.4, -1, 0), bar: V.front),
        rightLeg: const Leg(V(7, 88, 42), knee: V.up, toes: V(0.05, 0.9, 0.5)),
      ),
    );
  }),
};
