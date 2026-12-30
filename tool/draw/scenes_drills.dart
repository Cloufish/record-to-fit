import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'scenes_body.dart' show palm;
import 'scenes_sport.dart';
import 'solids.dart';
import 'stage.dart';

// Sprint and jump drills, medicine ball throws and strongman events.

/// Running with the knee of one leg up and the other foot on the floor. [x] is
/// 1 for the right knee, -1 for the left one.
Pose _highKnee(double x, {double forward = 6, double knee = 40}) {
  final up = Leg(V(9, 14, 8 + knee), toes: const V(0, 1, -0.1)),
      down = Leg(const V(9, -8, 13), toes: const V(0, 1, -0.5));
  return stand(
    x > 0 ? runBack : runFront,
    left: (x > 0 ? runFront : runBack).mirrored,
    down: 1,
    forward: forward,
    rightLeg: x > 0 ? up : down,
    leftLeg: (x > 0 ? down : up).mirrored,
  );
}

/// In the air between two steps, the right foot ahead.
Pose _stride({double z = 95, double forward = 12}) => air(
  runBack,
  V(0, 0, z),
  const V(9, 36, -50),
  forward: forward,
  leftFeet: const V(-8, -48, -64),
  left: runFront.mirrored,
);

final drillPictures = <String, Picture>{
  // ---- Jumps
  'box-skip': Picture(Eye(64, 13), (s) {
    for (final y in [0.0, 170.0]) {
      s.box(V(0, y, 14), const V(52, 44, 28));
    }
    s.man(
      s.pick(
        moved(_highKnee(1), const V(0, -58, 0)),
        moved(_highKnee(-1, knee: 46), const V(0, 0, 28)),
        moved(_stride(z: 104), const V(0, 82, 0)),
      ),
    );
  }),
  'side-hop-sprint': Picture(Eye(16, 10), (s) {
    s.cone(V.zero);
    s.man(
      s.pick(
        moved(
          stand(runFront, down: 24, back: 16, forward: 30, nod: -14),
          const V(44, 0, 0),
        ),
        air(swungUp, const V(0, -4, 124), const V(8, -14, -58), forward: 10),
        moved(_stride(), const V(-58, 40, 0)),
      ),
    );
  }),
  'cone-circle': Picture(Eye(24, 16), (s) {
    s.cone(V.zero);
    // Around the cone, which stays on the left.
    final a = s.pick(-55.0, 0.0, 55.0);
    s.man(
      placed(
        moved(
          _highKnee(s.pick(1, -1, 1), knee: 34, forward: 4),
          const V(46, 0, 0),
        ),
        a,
      ),
    );
  }),
  'one-leg-cone-hop': Picture(Eye(62, 11), (s) {
    for (final y in [-52.0, 52.0, 156.0]) {
      s.cone(V(0, y, 0), height: 26);
    }
    const under = Leg(V(5, 0, ankleHeight)),
        lifted = Leg(V(-9, 6, 44), toes: V(0, 1, -0.2));
    Pose low(double y) => moved(
      stand(
        runFront,
        down: 14,
        back: 8,
        forward: 18,
        nod: -8,
        rightLeg: under,
        leftLeg: lifted,
      ),
      V(0, y, 0),
    );
    s.man(
      s.pick(
        low(0),
        air(
          swungUp,
          const V(0, 52, 122),
          const V(6, -4, -74),
          forward: 8,
          leftFeet: const V(-9, 22, -42),
        ),
        low(104),
      ),
    );
  }),
  'box-stride-jump': Picture(Eye(22, 10), (s) {
    s.box(const V(30, 0, 17), const V(44, 50, 34));
    Pose low() => Pose(
      hips: const V(4, -8, 84),
      up: lean(20),
      front: lean(110),
      nod: -10,
      right: runBack,
      rightLeg: const Leg(V(20, 4, 42), toes: V(0.1, 1, 0)),
      leftLeg: const Leg(V(-12, -2, ankleHeight), toes: V(-0.1, 1, 0)),
    );
    s.man(
      s.pick(
        low(),
        Pose(
          hips: const V(10, -2, 124),
          up: lean(4),
          front: lean(94),
          right: swungUp,
          rightLeg: const Leg(V(20, 0, 46), toes: V(0.1, 1, -0.4)),
          leftLeg: const Leg(V(0, 16, 78), toes: V(0, 1, -0.2)),
        ),
        Pose(
          hips: const V(10, 0, 150),
          up: V.up,
          front: V.front,
          right: swungUp,
          rightLeg: const Leg(V(18, -2, 66), toes: V(0.1, 0.7, -1)),
          leftLeg: const Leg(V(0, 22, 108), toes: V(0, 1, -0.2)),
        ),
      ),
    );
  }),

  // ---- Running
  'carioca': Picture(Eye(14, 9), (s) {
    const arms = Arm.chest(
      V(44, 22, 22),
      elbow: V(1, -0.6, -0.4),
      hand: Hand.relaxed,
    );
    s.man(
      s.pick(
        stand(arms, down: 9, back: 4, forward: 8, feet: 24),
        // The right foot goes behind the left one, then its knee comes up.
        stand(
          arms,
          down: 8,
          forward: 6,
          twist: -14,
          rightLeg: const Leg(V(-24, -20, 12), toes: V(-0.2, 1, -0.3)),
          leftLeg: const Leg(V(-6, 6, ankleHeight), toes: V(-0.1, 1, 0)),
        ),
        stand(
          arms,
          down: 2,
          forward: 4,
          twist: 12,
          rightLeg: const Leg(V(-6, 18, 58), toes: V(-0.1, 1, -0.2)),
          leftLeg: const Leg(V(-10, -2, 12), toes: V(-0.1, 1, -0.4)),
        ),
      ),
    );
  }),
  'claw-run': Picture(Eye(68, 9), (s) {
    s.man(
      s.pick(
        // The knee up, the foot reaching for the floor, the heel to the seat.
        _highKnee(1, forward: 8, knee: 46),
        stand(
          runFront,
          left: runBack.mirrored,
          down: 5,
          forward: 8,
          rightLeg: const Leg(V(9, 26, 11), toes: V(0, 1, 0.2)),
          leftLeg: const Leg(V(-9, -30, 34), toes: V(0, 0.6, -1)),
        ),
        stand(
          runFront,
          left: runBack.mirrored,
          down: 2,
          forward: 10,
          rightLeg: const Leg(
            V(9, -30, 74),
            toes: V(0, -0.5, -1),
            knee: V(0, 1, -0.4),
          ),
          leftLeg: const Leg(V(-9, 4, 11), toes: V(0, 1, -0.3)),
        ),
      ),
    );
  }),
  'kneeling-arm-drill': Picture(Eye(62, 9), (s) {
    final x = s.pick(1.0, 0.0, -1.0);
    const between = Arm.chest(
      V(25, 6, 2),
      elbow: V(0.5, -1, -0.2),
      hand: Hand.relaxed,
    );
    s.man(
      Pose(
        hips: const V(0, 0, 51),
        up: lean(5),
        front: lean(95),
        right: x > 0 ? runFront : (x < 0 ? runBack : between),
        left: (x > 0 ? runBack : (x < 0 ? runFront : between)).mirrored,
        rightLeg: const Leg(V(11, -42, 12), toes: V(0, 0.5, -1)),
        leftLeg: const Leg(V(-11, 42, ankleHeight)),
      ),
    );
  }),
  'sprint-start': Picture(Eye(64, 9), (s) {
    s.box(const V(0, 34, 0.4), const V(90, 5, 0.8));
    s.man(
      s.pick(
        stand(
          const Arm(
            V(14, 31, 6),
            elbow: V(1, -0.4, 0),
            hand: Hand.flat,
            fingers: V(0.2, 1, 0),
          ),
          left: const Arm.chest(
            V(-22, -34, 8),
            elbow: V(-0.4, -1, 0.6),
            hand: Hand.relaxed,
          ),
          down: 38,
          back: 24,
          forward: 84,
          nod: -14,
          rightLeg: const Leg(V(12, -34, 14), toes: V(0, 1, -0.7)),
          leftLeg: const Leg(V(-10, 12, ankleHeight)),
        ),
        moved(
          stand(
            runBack,
            left: const Arm.chest(
              V(-18, 34, 34),
              elbow: V(-0.6, -0.4, -1),
              hand: Hand.relaxed,
            ),
            down: 14,
            back: -18,
            forward: 46,
            nod: -16,
            rightLeg: const Leg(V(10, 20, 44), toes: V(0, 1, -0.4)),
            leftLeg: const Leg(V(-10, -40, 15), toes: V(0, 1, -0.9)),
          ),
          const V(0, 46, 0),
        ),
        moved(_stride(forward: 24, z: 93), const V(0, 128, 0)),
      ),
    );
  }),

  // ---- Medicine ball
  'chest-push-run': Picture(Eye(60, 9), (s) {
    final at = s.pick(
      const V(0, 34, 66),
      const V(0, 60, 122),
      const V(0, 214, 128),
    );
    final (r, l) = onBall(at);
    s
      ..man(
        s.pick(
          stand(r, left: l, down: 22, back: 18, forward: 38, nod: -16),
          moved(
            stand(
              Arm(r.grip - const V(0, 30, 0), elbow: r.elbow, hand: r.hand),
              left: Arm(
                l.grip - const V(0, 30, 0),
                elbow: l.elbow,
                hand: l.hand,
              ),
              down: 9,
              forward: 14,
              rightLeg: const Leg(V(10, 28, ankleHeight)),
              leftLeg: const Leg(V(-10, -36, 16), toes: V(0, 1, -0.8)),
            ),
            const V(0, 30, 0),
          ),
          moved(_stride(forward: 16), const V(0, 104, 0)),
        ),
      )
      ..ball(at, 13);
  }),
  'partner-ball-return': Picture(Eye(66, 9), (s) {
    const far = 214.0;
    final at = s.pick(
      const V(0, far - 34, 122),
      const V(0, 64, 122),
      const V(0, 128, 132),
    );
    final (r, l) = onBall(at);
    // Towards the ball after it has left the hands.
    final (r2, l2) = onBall(const V(0, 72, 128));
    s
      ..man(
        s.pick(
          stand(
            const Arm(
              V(14, 30, 5),
              elbow: V(1, -0.4, 0),
              hand: Hand.flat,
              fingers: V.front,
            ),
            left: const Arm.chest(
              V(-24, -8, 0),
              elbow: V(-0.6, -1, 0.3),
              hand: Hand.relaxed,
            ),
            down: 44,
            back: 32,
            forward: 72,
            nod: -34,
            rightLeg: const Leg(V(12, -30, 14), toes: V(0, 1, -0.6)),
            leftLeg: const Leg(V(-12, 0, ankleHeight)),
          ),
          stand(r, left: l, down: 16, back: 6, forward: 22, nod: -8),
          stand(
            r2,
            left: l2,
            down: 9,
            forward: 14,
            rightLeg: const Leg(V(12, 28, ankleHeight)),
            leftLeg: const Leg(V(-12, -28, 13), toes: V(0, 1, -0.5)),
          ),
        ),
      )
      ..partner(
        placed(
          stand(
            Arm(
              s.pick(
                const V(-12, far - 26, 122),
                const V(-13, far - 60, 126),
                const V(-14, far - 52, 128),
              ),
              elbow: const V(1, -0.3, -0.6),
              hand: Hand.flat,
              fingers: -V.front,
            ),
            left: Arm(
              s.pick(
                const V(12, far - 26, 122),
                const V(13, far - 60, 126),
                const V(14, far - 52, 128),
              ),
              elbow: const V(-1, -0.3, -0.6),
              hand: Hand.flat,
              fingers: -V.front,
            ),
            down: 7,
            forward: s.pick(2, 10, 6),
            rightLeg: const Leg(V(12, 18, ankleHeight)),
            leftLeg: const Leg(V(-12, -24, 11), toes: V(0, 1, -0.3)),
          ),
          180,
          const V(0, far, 0),
        ),
      )
      ..ball(at, 13);
  }),
  'heavy-bag-thrust': Picture(Eye(52, 9), (s) {
    final a = s.pick(-3.0, 8.0, 24.0) * pi / 180;
    const top = V(0, 62, 252);
    final down = V(0, sin(a), -cos(a));
    s
      ..solids.add(Rod(500, top + down * 62, top + down * 176, 17, edge: 4))
      ..cable(top, top + down * 62 + const V(12, 0, 0))
      ..cable(top, top + down * 62 - const V(12, 0, 0));
    final hand = top + down * 122 + V(4, -19 * cos(a), 0);
    s.man(
      stand(
        Arm(
          hand,
          elbow: const V(0.8, -0.8, -0.5),
          hand: Hand.flat,
          fingers: V.up,
        ),
        left: const Arm.chest(
          V(-16, 20, 32),
          elbow: V(-0.7, -0.4, -1),
          bar: V.up,
        ),
        twist: s.pick(34, 8, -28),
        down: 11,
        back: s.pick(6, -2, -16),
        forward: s.pick(2, 8, 16),
        rightLeg: const Leg(V(14, -34, 10), toes: V(0.4, 1, -0.2)),
        leftLeg: const Leg(V(-12, 26, ankleHeight)),
      ),
    );
  }),

  // ---- Push-ups that jump
  'drop-push': Picture(Eye(20, 26), (s) {
    for (final m in [1.0, -1.0]) {
      s.box(V(48 * m, 52, 10), const V(34, 40, 20));
    }
    s.man(
      s.pick(
        plank(palm(42, 52, z: 20), shoulder: 76, y: 52),
        plank(
          const Arm(
            V(27, 56, 24),
            elbow: V(1, -0.5, 0),
            hand: Hand.flat,
            fingers: V.front,
          ),
          shoulder: 66,
          y: 52,
        ),
        plank(palm(21, 56), shoulder: 38, y: 52),
      ),
    );
  }),
  'incline-push-up-jump': Picture(Eye(26, 26), (s) {
    s.box(const V(0, -98, 15), const V(56, 40, 30));
    for (final m in [1.0, -1.0]) {
      s.box(V(41 * m, 52, 7), const V(28, 40, 14));
    }
    Pose at(Arm arm, double shoulder) =>
        plank(arm, shoulder: shoulder, y: 48, feet: 44);
    s.man(
      s.pick(
        at(palm(18, 52), 32),
        at(
          const Arm(
            V(30, 54, 28),
            elbow: V(1, -0.5, 0),
            hand: Hand.flat,
            fingers: V.front,
          ),
          76,
        ),
        at(palm(38, 52, z: 14), 58),
      ),
    );
  }),

  // ---- Strongman
  'stone-trainer': Picture(Eye(40, 9), (s) {
    // A thick roll to hug, with the plates hanging under it.
    final at = s.pick(
      const V(0, 17, 47),
      const V(0, 26, 82),
      const V(0, 23, 118),
    );
    final arm = Arm(
      at + const V(5, 14, -2),
      elbow: const V(1, 0.4, -0.1),
      hand: Hand.relaxed,
    );
    s.man(
      s.pick(
        stand(arm, down: 40, back: 26, forward: 62, nod: -14, feet: 29),
        stand(arm, down: 33, back: 24, forward: 30, nod: -10, feet: 27),
        stand(arm, down: 2, back: -3, forward: -4, feet: 25),
      ),
    );
    s
      ..solids.add(Rod(540, at - V.right * 23, at + V.right * 23, 10, edge: 2))
      ..post(at - V.up * 8, at - V.up * 42, 5);
    for (final z in [-31.0, -36.0, -41.0]) {
      s.disc(at + V(0, 0, z), V.up, r: 19, thick: 4);
    }
  }),
  'conans-wheel': Picture(Eye(20, 15), (s) {
    // A beam that turns around a post, held in the crook of the elbows.
    const z = 108.0;
    final x = s.pick(1.0, 0.0, -1.0);
    final f = s.man(
      stand(
        const Arm.chest(V(-5, 27, 24), elbow: V(0.7, -0.2, -1)),
        left: const Arm.chest(V(5, 25, 20), elbow: V(-0.7, -0.2, -1)),
        down: 7,
        forward: -5,
        rightLeg: x > 0
            ? const Leg(V(10, 24, 9), toes: V(0.1, 1, 0.2))
            : (x < 0
                  ? const Leg(V(10, -26, 13), toes: V(0, 1, -0.5))
                  : const Leg(V(10, 2, ankleHeight))),
        leftLeg: x > 0
            ? const Leg(V(-10, -26, 13), toes: V(0, 1, -0.5))
            : (x < 0
                  ? const Leg(V(-10, 24, 9), toes: V(-0.1, 1, 0.2))
                  : const Leg(V(-10, -12, 24), toes: V(0, 1, -0.6))),
      ),
    );
    final y = f.chest(0, 17, 16).y;
    s
      ..solids.add(Rod(540, V(34, y, z), V(-176, y, z), 3.2))
      ..box(V(-176, y, 4), const V(70, 70, 8))
      ..post(V(-176, y, 8), V(-176, y, z + 8), 9);
    for (final k in [-104.0, -109.0, -114.0]) {
      s.disc(V(k, y, z), V.right, r: 23, thick: 4);
    }
  }),
  'power-stairs': Picture(Eye(66, 10), (s) {
    // Three steps up. The weight swings from the floor to the first one.
    for (final (i, z) in [30.0, 60.0, 90.0].indexed) {
      s.box(V(0, 66.0 + i * 46, z / 2), V(96, 46, z));
    }
    final grip = s.pick(
      const V(0, 20, 52),
      const V(0, 34, 84),
      const V(0, 62, 82),
    );
    final d = s.pick(-V.up, const V(0, 0.42, -0.9), -V.up);
    final arm = Arm(grip + const V(9, 0, 0), elbow: const V(1, -0.4, 0));
    s
      ..man(
        s.pick(
          stand(arm, down: 32, back: 22, forward: 38, nod: -18, feet: 27),
          stand(arm, down: 12, back: 6, forward: 2, feet: 26),
          stand(arm, down: 10, back: -4, forward: 26, nod: -10, feet: 24),
        ),
      )
      ..rod(grip - V.right * 17, grip + V.right * 17, 1.7)
      ..rod(grip, grip + d * 50, 2.4);
    for (final k in [36.0, 41.5, 47.0]) {
      s.disc(grip + d * k, d, r: 19, thick: 4.6);
    }
  }),
};
