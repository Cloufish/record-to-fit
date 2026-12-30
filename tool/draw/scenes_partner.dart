import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'scenes_abs.dart' show beside;
import 'scenes_cable.dart' show kneel;
import 'solids.dart';
import 'stage.dart';

// Stretches with a partner. The last frame is where the partner pushes to.

const _flatLeft = Leg(V(-10, 86, 9), knee: V.up, toes: V(-0.1, 0.2, 1));
const _handsBehindHead = Arm.chest(
  V(3, -11, 56),
  elbow: V(1, 0.1, 0.1),
  hand: Hand.relaxed,
);

/// A hand of the partner, which holds on at [at].
Arm _hold(V at, {V elbow = const V(1, -0.4, -0.6)}) =>
    Arm(at, elbow: elbow, hand: Hand.relaxed);

/// Sitting with the knees up and the feet on the floor.
const _bentLeg = Leg(V(14, 50, ankleHeight), knee: V(0.1, 0, 1));

final partnerPictures = <String, Picture>{
  // ---- Lying on the back
  'partner-groin-legs-up': Picture(Eye(142, 16), (s) {
    final a = s.mix(20, 42) * pi / 180;
    final foot = const V(9.5, 0, 10.5) + V(sin(a), 0.04, cos(a)) * 84;
    s
      ..man(
        supine(
          beside,
          rightLeg: Leg(
            foot,
            knee: const V(0, -1, 0),
            toes: const V(0.1, -0.5, 1),
          ),
        ),
      )
      ..partner(
        placed(
          stand(
            _hold(foot.mirrored + const V(-5, 4, 2)),
            left: _hold(
              foot + const V(5, 4, 2),
              elbow: const V(-1, -0.4, -0.6),
            ),
            down: s.mix(2, 8),
            forward: s.mix(18, 36),
            nod: 10,
          ),
          180,
          const V(0, 48, 0),
        ),
      );
  }),
  'partner-groin-bent-legs': Picture(Eye(152, 26), (s) {
    final f = s.man(
      supine(
        beside,
        rightLeg: Leg(
          const V(4, 40, 9),
          knee: V(1, 0, s.mix(0.9, 0.1)),
          toes: const V(0.3, 0.8, 0.3),
        ),
      ),
    );
    s.partner(
      placed(
        kneel(
          _hold(f.leftKnee + const V(-1, 2, 8)),
          left: _hold(
            f.rightKnee + const V(1, 2, 8),
            elbow: const V(-1, -0.4, -0.6),
          ),
          forward: s.mix(34, 46),
          nod: 6,
        ),
        180,
        const V(0, 72, 0),
      ),
    );
  }),
  'partner-knee-across': Picture(Eye(40, 24), (s) {
    // The left knee is pushed over to the right.
    final f = s.man(
      Pose(
        hips: const V(0, 0, 13),
        up: const V(0, -1, 0),
        front: V(s.mix(0.45, 0.8), 0, 0.6),
        twist: s.mix(-30, -46),
        nod: 4,
        right: const Arm(V(42, 6, 16), elbow: V(1, 0, 0), hand: Hand.relaxed),
        left: const Arm(
          V(-74, -44, 5),
          elbow: V(-1, 0, 0),
          hand: Hand.flat,
          fingers: V(-1, 0, 0),
        ),
        rightLeg: const Leg(
          V(4, 86, 9),
          knee: V(1, 0, 0.4),
          toes: V(0.6, 0.2, 1),
        ),
        leftLeg: Leg(
          V(s.mix(34, 46), 46, s.mix(26, 10)),
          knee: const V(1, -0.6, 0.2),
          toes: const V(0.8, 1, 0),
        ),
      ),
    );
    s.partner(
      placed(
        kneel(
          _hold(f.chest(-17, 9, 31)),
          left: _hold(
            f.leftKnee.lerp(const V(0, 0, 20), 0.3) + const V(0, 0, 9),
            elbow: const V(-1, -0.4, -0.6),
          ),
          forward: 44,
          nod: 4,
        ),
        -90,
        const V(-36, -8, 0),
      ),
    );
  }),
  'partner-glute': Picture(Eye(16, 26), (s) {
    final f = s.man(
      supine(
        beside,
        rightLeg: Leg(
          V(-24, s.mix(4, -10), s.mix(50, 46)),
          knee: V(1, -0.9, s.mix(0.4, 0.2)),
          toes: const V(-0.4, 0.4, 0.8),
        ),
        leftLeg: _flatLeft,
      ),
    );
    s.partner(
      placed(
        kneel(
          _hold(f.pose.rightLeg.ankle + const V(3, 3, 5)),
          left: _hold(
            f.rightKnee + const V(3, 2, 7),
            elbow: const V(-1, -0.4, -0.6),
          ),
          forward: s.mix(26, 34),
          nod: 6,
        ),
        90,
        const V(50, 8, 0),
      ),
    );
  }),
  'partner-hamstring': Picture(Eye(-66, 12), (s) {
    final a = s.mix(78, 108) * pi / 180;
    final foot = const V(9.5, 0, 10.5) + V(0, cos(a), sin(a)) * 86;
    s.man(
      supine(
        beside,
        rightLeg: Leg(
          foot,
          knee: V(0, -sin(a), cos(a)),
          toes: V(0, -0.7 * sin(a), 0.7),
        ),
        leftLeg: _flatLeft,
      ),
    );
    s.partner(
      placed(
        kneel(
          _hold(foot + const V(-4, 5, 0)),
          left: _hold(
            const V(9.5, 0, 10.5).lerp(foot, 0.62) + const V(5, 8, 0),
            elbow: const V(-1, -0.4, -0.6),
          ),
          forward: s.mix(-2, 16),
        ),
        180,
        const V(16, 50, 0),
      ),
    );
  }),

  // ---- Lying on the front
  'partner-prone-quad': Picture(Eye(-58, 14), (s) {
    final f = s.man(
      prone(
        const Arm(V(-4, 62, 6), elbow: V(1, 0.3, 0), hand: Hand.relaxed),
        hips: const V(0, 0, 10.5),
        tilt: 2,
        nod: -4,
        rightLeg: Leg(
          s.move(const V(10, -34, 60), const V(10, -10, 46)),
          knee: const V(0, -1, 0.1),
          toes: s.move(const V(0, 0.5, 1), const V(0, 1, 0.5)),
        ),
        leftLeg: const Leg(
          V(-9, -85, 8),
          knee: V(0, 0, -1),
          toes: V(0, -1, -0.2),
        ),
      ),
    );
    s.partner(
      placed(
        kneel(
          _hold(f.pose.rightLeg.ankle + const V(2, -4, 6)),
          left: _hold(
            f.rightKnee + const V(6, 2, 2),
            elbow: const V(-1, -0.4, -0.6),
          ),
          forward: 36,
          nod: 6,
        ),
        90,
        const V(52, -34, 0),
      ),
    );
  }),

  // ---- Sitting on the floor
  'partner-chest-elbows': Picture(Eye(6, 13), (s) {
    final f = s.man(
      floorSit(
        Arm.chest(
          _handsBehindHead.grip,
          elbow: V(1, s.mix(0.45, -0.35), 0.1),
          hand: Hand.relaxed,
        ),
        bend: s.mix(2, -8),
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
      ),
    );
    s.partner(
      placed(
        kneel(
          _hold(f.rightElbow + const V(3, -2, 1)),
          left: _hold(
            f.leftElbow + const V(-3, -2, 1),
            elbow: const V(-1, -0.4, -0.6),
          ),
          nod: 8,
        ),
        0,
        const V(0, -40, 0),
      ),
    );
  }),
  'partner-lat': Picture(Eye(4, 12), (s) {
    final f = s.man(
      floorSit(
        const Arm.chest(V(6, -15, 44), elbow: V(0.3, 0, 1), hand: Hand.relaxed),
        left: const Arm(
          V(-26, 10, 10),
          elbow: V(-1, -0.4, 0.2),
          hand: Hand.relaxed,
        ),
        side: s.mix(0, -16),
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
      ),
    );
    s.partner(
      placed(
        kneel(
          _hold(f.rightElbow + const V(5, -1, -4)),
          left: _hold(f.chest(-15, -4, 38), elbow: const V(-1, -0.4, -0.6)),
          nod: 8,
        ),
        0,
        const V(6, -40, 0),
      ),
    );
  }),
  'partner-triceps': Picture(Eye(76, 10), (s) {
    final f = s.man(
      floorSit(
        Arm.chest(
          V(8, -17, s.mix(50, 38)),
          elbow: V(0.2, s.mix(0.25, 0), 1),
          hand: Hand.relaxed,
        ),
        left: const Arm(
          V(-24, 14, 12),
          elbow: V(-1, -0.4, 0.2),
          hand: Hand.relaxed,
        ),
        rightLeg: _bentLeg,
      ),
    );
    s.partner(
      placed(
        kneel(
          _hold(f.rightElbow + const V(2, 3, 5)),
          left: _hold(
            f.rightFist + const V(0, -5, 4),
            elbow: const V(-1, -0.4, -0.6),
          ),
          nod: 8,
        ),
        0,
        const V(4, -50, 0),
      ),
    );
  }),
  'partner-biceps': Picture(Eye(66, 10), (s) {
    final f = s.man(
      floorSit(
        Arm.reach(
          V(0.1, -1, s.mix(-0.6, -0.05)).unit * 62,
          elbow: const V(0.6, 0, -1),
          hand: Hand.relaxed,
        ),
        forward: s.mix(4, 12),
        rightLeg: _bentLeg,
      ),
    );
    s.partner(
      placed(
        stand(
          _hold(f.rightFist + const V(3, -2, 3)),
          left: _hold(
            f.leftFist + const V(-3, -2, 3),
            elbow: const V(-1, -0.4, -0.6),
          ),
          down: 14,
          back: 12,
          forward: s.mix(44, 30),
          nod: -6,
        ),
        0,
        const V(0, -88, 0),
      ),
    );
  }),
  'partner-front-deltoid': Picture(Eye(24, 13), (s) {
    final f = s.man(
      floorSit(
        Arm.reach(
          V(1, s.mix(-0.25, -0.85), 0.02).unit * 62,
          elbow: const V(0.2, -1, -0.2),
          hand: Hand.flat,
          fingers: V(1, s.mix(-0.25, -0.85), 0),
        ),
        rightLeg: _bentLeg,
      ),
    );
    s.partner(
      placed(
        kneel(
          _hold(f.rightFist + const V(-4, 1, 5)),
          left: _hold(
            f.leftFist + const V(4, 1, 5),
            elbow: const V(-1, -0.4, -0.6),
          ),
          forward: s.mix(18, 4),
          nod: 6,
        ),
        0,
        const V(0, -46, 0),
      ),
    );
  }),
  'partner-seated-glute': Picture(Eye(62, 12), (s) {
    final f = s.man(
      floorSit(
        const Arm(V(6, 34, 46), elbow: V(1, -0.2, 0), hand: Hand.relaxed),
        left: const Arm(
          V(-20, 34, 44),
          elbow: V(-1, -0.2, 0),
          hand: Hand.relaxed,
        ),
        forward: s.mix(6, 26),
        bend: s.mix(4, 14),
        nod: 6,
        rightLeg: const Leg(
          V(-18, 32, 50),
          knee: V(1, 0.4, 0.4),
          toes: V(-0.7, 0.5, 0.4),
        ),
        leftLeg: _bentLeg.mirrored,
      ),
    );
    s.partner(
      placed(
        kneel(
          _hold(f.chest(12, -12, 32)),
          left: _hold(f.chest(-12, -12, 32), elbow: const V(-1, -0.4, -0.6)),
          forward: s.mix(10, 28),
          nod: 4,
        ),
        0,
        V(0, s.mix(-54, -46), 0),
      ),
    );
  }),
  'partner-seated-hamstring': Picture(Eye(66, 11), (s) {
    final f = s.man(
      floorSit(
        s.pick(
          const Arm(V(12, 58, 22), elbow: V(1, -0.2, 0), hand: Hand.relaxed),
          const Arm(V(12, 70, 20), elbow: V(1, -0.2, 0), hand: Hand.relaxed),
          const Arm(V(12, 82, 20), elbow: V(1, -0.2, 0), hand: Hand.relaxed),
        ),
        forward: s.mix(18, 44),
        bend: s.mix(8, 26),
        nod: 4,
      ),
    );
    s.partner(
      placed(
        kneel(
          _hold(f.chest(12, -12, 31)),
          left: _hold(f.chest(-12, -12, 31), elbow: const V(-1, -0.4, -0.6)),
          forward: s.mix(14, 34),
          nod: 4,
        ),
        0,
        V(0, s.mix(-46, -32), 0),
      ),
    );
  }),
};
