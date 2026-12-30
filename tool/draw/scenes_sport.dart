import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'scenes_dumbbell.dart' show idle;
import 'solids.dart';
import 'stage.dart';

const _swungBack = Arm.reach(
  V(6, -42, -44),
  elbow: V(0.6, -0.4, -1),
  hand: Hand.relaxed,
);
const _swungUp = Arm.reach(
  V(6, 34, 50),
  elbow: V(0.6, 0.4, -1),
  hand: Hand.relaxed,
);
const _reachUp = Arm.reach(
  V(3, 4, 64),
  elbow: V(1, 0.4, 0),
  hand: Hand.relaxed,
);
const _forward = Arm.reach(
  V(2, 50, 4),
  elbow: V(0.8, -0.2, -1),
  hand: Hand.relaxed,
);

Pose _load([Arm arm = _swungBack, double floor = 0, double y = 0]) {
  final p = stand(
    arm,
    down: 32,
    back: 24,
    forward: 44,
    nod: -26,
    feet: 13,
    floor: floor,
  );
  return _moved(p, V(0, y, 0));
}

Pose _moved(Pose p, V by) => Pose(
  hips: p.hips + by,
  up: p.up,
  front: p.front,
  bend: p.bend,
  twist: p.twist,
  side: p.side,
  nod: p.nod,
  right: p.right,
  left: p.left,
  rightLeg: Leg(
    p.rightLeg.ankle + by,
    knee: p.rightLeg.knee,
    toes: p.rightLeg.toes,
  ),
  leftLeg: Leg(
    p.leftLeg.ankle + by,
    knee: p.leftLeg.knee,
    toes: p.leftLeg.toes,
  ),
);

/// In the air with the hips at [hips] and the ankles [feet] away from them.
Pose _air(
  Arm arm,
  V hips,
  V feet, {
  double forward = 8,
  V toes = const V(0.1, 0.8, -0.8),
  V? leftFeet,
  Arm? left,
}) => Pose(
  hips: hips,
  up: lean(forward),
  front: lean(forward + 90),
  right: arm,
  left: left,
  nod: -4,
  rightLeg: Leg(hips + feet, toes: toes),
  leftLeg: Leg(hips + (leftFeet ?? feet.mirrored), toes: toes.mirrored),
);

/// A lunge with the right or the left foot in front.
Pose _lunge(double x, Arm right, Arm left, {double down = 40}) {
  const front = Leg(V(10, 36, ankleHeight)),
      back = Leg(V(10, -46, 14), toes: V(0, 1, -0.7), knee: V(0, 1, -0.6));
  return stand(
    right,
    left: left,
    down: down,
    forward: 5,
    rightLeg: x > 0 ? front : back,
    leftLeg: (x > 0 ? back : front).mirrored,
  );
}

const _runFront = Arm.chest(
  V(20, 26, 22),
  elbow: V(0.4, -1, -0.5),
  hand: Hand.relaxed,
);
const _runBack = Arm.chest(
  V(25, -16, 0),
  elbow: V(0.6, -1, 0.3),
  hand: Hand.relaxed,
);

/// Both hands on a ball of radius [r].
(Arm, Arm) _onBall(
  V at, {
  double r = 13,
  V elbow = const V(1, -0.3, -0.6),
  V fingers = V.front,
}) {
  final a = Arm(
    at + V(r * 0.92, -r * 0.55, 0),
    elbow: elbow,
    hand: Hand.flat,
    fingers: fingers + const V(-0.1, 0, 0),
  );
  final b = Arm(
    at + V(-r * 0.92, -r * 0.55, 0),
    elbow: elbow.mirrored,
    hand: Hand.flat,
    fingers: fingers + const V(0.1, 0, 0),
  );
  return (a, b);
}

void _hurdle(Stage s, double y, {bool across = true}) {
  final d = across ? V.right : V.front;
  s.rod(V(0, y, 30) - d * 30, V(0, y, 30) + d * 30, 2.6);
  for (final m in [1.0, -1.0]) {
    s
      ..rod(V(0, y, 2) + d * (30 * m), V(0, y, 30) + d * (30 * m), 2.6)
      ..post(
        V(0, y, 2) + d * (30 * m) - (across ? V.front : V.right) * 12,
        V(0, y, 2) + d * (30 * m) + (across ? V.front : V.right) * 12,
        4,
      );
  }
}

void _sled(Stage s, double y, {bool handles = true}) {
  s
    ..box(V(0, y + 6, 4), const V(52, 92, 6))
    ..rod(V(0, y + 12, 6), V(0, y + 12, 50), 2.6);
  for (final z in [11.0, 16.5]) {
    s.disc(V(0, y + 12, z), V.up, r: 21, thick: 5);
  }
  if (!handles) return;
  for (final m in [1.0, -1.0]) {
    s.rod(V(20 * m, y - 30, 6), V(20 * m, y - 34, 104), 2.2);
  }
}

/// Leaning into a sled, one leg driving.
Pose _drive(double x, Arm arm) {
  const front = Leg(V(10, 8, ankleHeight), toes: V(0, 1, -0.1)),
      back = Leg(V(10, -66, 15), toes: V(0, 1, -0.9), knee: V(0, 1, -0.4));
  if (x == 0) {
    return stand(
      arm,
      down: 22,
      back: 14,
      forward: 54,
      nod: -22,
      rightLeg: const Leg(V(10, -34, 12), toes: V(0, 1, -0.3)),
      leftLeg: const Leg(V(-10, -28, 26), toes: V(0, 1, -0.6)),
    );
  }
  return stand(
    arm,
    down: 22,
    back: 14,
    forward: 54,
    nod: -22,
    rightLeg: x > 0 ? front : back,
    leftLeg: (x > 0 ? back : front).mirrored,
  );
}

/// Walking, the right or left foot in front.
Pose _walk(
  double x,
  Arm right, {
  Arm? left,
  double forward = 4,
  double down = 5,
}) {
  const front = Leg(V(10, 26, 9), toes: V(0.1, 1, 0.2)),
      back = Leg(V(10, -30, 13), toes: V(0, 1, -0.5));
  const under = Leg(V(10, 2, ankleHeight)),
      lifted = Leg(V(10, -14, 24), toes: V(0, 1, -0.6));
  return stand(
    right,
    left: left,
    down: down,
    forward: forward,
    rightLeg: x > 0 ? front : (x < 0 ? back : under),
    leftLeg: (x > 0 ? back : (x < 0 ? front : lifted)).mirrored,
  );
}

final sportPictures = <String, Picture>{
  // ---- Jumps
  'box-jump': Picture(Eye(60, 9), (s) {
    s.box(const V(0, 84, 23), const V(56, 46, 46));
    s.man(
      s.pick(
        _load(),
        _air(_swungUp, const V(0, 42, 128), const V(8, 6, -58)),
        _load(_forward, 46, 84),
      ),
    );
  }),
  'lateral-box-jump': Picture(Eye(18, 9), (s) {
    s.box(const V(-74, 0, 18), const V(50, 50, 36));
    s.man(
      s.pick(
        _load(),
        _air(_swungUp, const V(-36, 0, 128), const V(6, -6, -60)),
        _moved(
          stand(_forward, down: 24, back: 16, forward: 28, nod: -14, floor: 36),
          const V(-74, 0, 0),
        ),
      ),
    );
  }),
  'box-shuffle': Picture(Eye(12, 9), (s) {
    s.box(const V(0, 0, 14), const V(48, 46, 28));
    final x = s.pick(1.0, 0.0, -1.0);
    s.man(
      x == 0
          ? _air(_swungUp, const V(0, 0, 134), const V(12, -6, -78), forward: 4)
          : Pose(
              hips: V(34 * x, -6, 88),
              up: lean(16),
              front: lean(106),
              right: _runFront,
              left: _runBack.mirrored,
              rightLeg: x > 0
                  ? const Leg(V(58, 0, ankleHeight), toes: V(0.2, 1, 0))
                  : const Leg(V(4, 2, 36), toes: V(0.1, 1, 0)),
              leftLeg: x > 0
                  ? const Leg(V(-4, 2, 36), toes: V(-0.1, 1, 0))
                  : const Leg(V(-58, 0, ankleHeight), toes: V(-0.2, 1, 0)),
            ),
    );
  }),
  'box-push-off': Picture(Eye(56, 9), (s) {
    s.box(const V(0, 26, 14), const V(50, 44, 28));
    Pose low(double x) {
      const up = Leg(V(10, 22, 36), toes: V(0.1, 1, 0)),
          down = Leg(V(10, -22, 12), toes: V(0, 1, -0.4));
      return stand(
        x > 0 ? _runBack : _runFront,
        left: (x > 0 ? _runFront : _runBack).mirrored,
        down: 6,
        forward: 12,
        rightLeg: x > 0 ? up : down,
        leftLeg: (x > 0 ? down : up).mirrored,
      );
    }

    s.man(
      s.pick(
        low(1),
        _air(
          _swungUp,
          const V(0, 4, 142),
          const V(8, 4, -82),
          forward: 2,
          leftFeet: const V(-8, 8, -58),
        ),
        low(1),
      ),
    );
  }),
  'box-sprint': Picture(Eye(60, 9), (s) {
    s.box(const V(0, 26, 18), const V(56, 40, 36));
    // One foot on the box, then the other.
    const up = Leg(V(10, 24, 44), toes: V(0.1, 1, 0)),
        down = Leg(V(10, -26, 13), toes: V(0, 1, -0.5));
    Pose step(double x) => stand(
      x > 0 ? _runBack : _runFront,
      left: (x > 0 ? _runFront : _runBack).mirrored,
      down: 5,
      forward: 14,
      rightLeg: x > 0 ? up : down,
      leftLeg: (x > 0 ? down : up).mirrored,
    );
    s.man(
      s.pick(
        step(1),
        _air(
          _runFront,
          const V(0, 0, 122),
          const V(8, 4, -72),
          left: _runBack.mirrored,
          leftFeet: const V(-8, -14, -74),
        ),
        step(-1),
      ),
    );
  }),
  'depth-jump': Picture(Eye(62, 15), (s) {
    s
      ..box(const V(0, -76, 18), const V(50, 46, 36))
      ..box(const V(0, 78, 26), const V(50, 46, 52));
    s.man(
      s.pick(
        _moved(stand(idle.mirrored, floor: 36, forward: 4), const V(0, -70, 0)),
        _load(),
        _moved(
          stand(_forward, down: 22, back: 16, forward: 28, nod: -14, floor: 52),
          const V(0, 78, 0),
        ),
      ),
    );
  }),
  'knee-tuck-jump': Picture(Eye(56, 9), (s) {
    const hands = Arm.chest(
      V(5, 34, 16),
      elbow: V(1, -0.2, -0.3),
      hand: Hand.flat,
      fingers: V(-1, 0.4, 0),
    );
    s.man(
      s.pick(
        stand(hands, down: 4, forward: 4),
        _load(hands),
        _air(hands, const V(0, 0, 138), const V(8, 16, -34), forward: 14),
      ),
    );
  }),
  'butt-kick-jump': Picture(Eye(62, 9), (s) {
    s.man(
      s.pick(
        stand(idle.mirrored, down: 4),
        _load(),
        _air(
          _swungUp,
          const V(0, 0, 130),
          const V(8, -42, -40),
          forward: 6,
          toes: const V(0, -0.6, -1),
        ),
      ),
    );
  }),
  'butt-kick-one-leg': Picture(Eye(62, 9), (s) {
    const up = Leg(V(-9, 24, 58), toes: V(0, 1, -0.4));
    s.man(
      s.pick(
        stand(
          _runBack,
          left: _runFront.mirrored,
          down: 2,
          rightLeg: const Leg(V(6, 0, ankleHeight)),
          leftLeg: up,
        ),
        stand(
          _swungBack,
          down: 26,
          back: 14,
          forward: 30,
          nod: -14,
          rightLeg: const Leg(V(5, 2, ankleHeight)),
          leftLeg: const Leg(V(-9, 12, 30), toes: V(0, 1, -0.4)),
        ),
        _air(
          _swungUp,
          const V(0, 0, 128),
          const V(8, -42, -38),
          forward: 6,
          toes: const V(0, -0.6, -1),
          leftFeet: const V(-9, 12, -44),
        ),
      ),
    );
  }),
  'rocket-jump': Picture(Eye(40, 9), (s) {
    s.man(
      s.pick(
        stand(idle.mirrored, down: 3),
        _load(),
        _air(
          _reachUp,
          const V(0, 0, 128),
          const V(8, -4, -86),
          forward: 0,
          toes: const V(0, 0.4, -1),
        ),
      ),
    );
  }),
  'split-jump': Picture(Eye(60, 9), (s) {
    s.man(
      s.pick(
        _lunge(1, _runBack, _runFront.mirrored),
        _air(
          _swungUp,
          const V(0, 0, 130),
          const V(8, 26, -80),
          forward: 2,
          leftFeet: const V(-8, -30, -76),
        ),
        _lunge(1, _runBack, _runFront.mirrored),
      ),
    );
  }),
  'scissors-jump': Picture(Eye(60, 9), (s) {
    s.man(
      s.pick(
        _lunge(1, _runBack, _runFront.mirrored),
        _air(
          _swungUp,
          const V(0, 0, 130),
          const V(8, 6, -84),
          forward: 2,
          leftFeet: const V(-8, -6, -84),
        ),
        _lunge(-1, _runFront, _runBack.mirrored),
      ),
    );
  }),
  'long-jump': Picture(Eye(70, 8), (s) {
    s.man(
      s.pick(
        _load(_swungBack, 0, -80),
        _air(
          _swungUp,
          const V(0, 6, 112),
          const V(9, 42, -58),
          forward: 26,
          toes: const V(0, 1, 0.4),
        ),
        _load(_forward, 0, 96),
      ),
    );
  }),
  'side-long-jump': Picture(Eye(14, 9), (s) {
    s.man(
      s.pick(
        _moved(
          stand(_swungBack, down: 24, back: 16, forward: 32, nod: -16, side: 8),
          const V(-70, 0, 0),
        ),
        _air(
          _swungUp,
          const V(0, 0, 122),
          const V(22, -4, -74),
          forward: 8,
          leftFeet: const V(-2, -14, -66),
        ),
        _moved(
          stand(_forward, down: 26, back: 18, forward: 32, nod: -16),
          const V(72, 0, 0),
        ),
      ),
    );
  }),
  'frog-hop': Picture(Eye(66, 9), (s) {
    const hands = Arm.chest(
      V(9.5, -7, 57),
      elbow: V(1, 0.1, 0.1),
      hand: Hand.relaxed,
    );
    Pose low(double y) => _moved(
      stand(
        hands,
        down: 48,
        back: 22,
        forward: 24,
        nod: -12,
        feet: 18,
        toes: 0.5,
      ),
      V(0, y, 0),
    );
    s.man(
      s.pick(
        low(-56),
        _air(hands, const V(0, 0, 112), const V(11, -14, -74), forward: 14),
        low(56),
      ),
    );
  }),
  'hurdle-hop': Picture(Eye(62, 9), (s) {
    _hurdle(s, 0);
    s.man(
      s.pick(
        _load(_swungBack, 0, -56),
        _air(_swungUp, const V(0, 0, 124), const V(8, -18, -54), forward: 14),
        _load(_forward, 0, 62),
      ),
    );
  }),
  'bench-jump': Picture(Eye(62, 9), (s) {
    s.bench(const V(0, 0, 40), along: V.right, length: 90);
    s.man(
      s.pick(
        _load(_swungBack, 0, -62),
        _air(_swungUp, const V(0, 0, 134), const V(8, -18, -54), forward: 14),
        _load(_forward, 0, 72),
      ),
    );
  }),
  'side-hurdle-hop': Picture(Eye(10, 9), (s) {
    _hurdle(s, 0, across: false);
    Pose low(double x) => _moved(
      stand(_runFront, down: 26, back: 18, forward: 32, nod: -16),
      V(x, 0, 0),
    );
    s.man(
      s.pick(
        low(50),
        _air(_swungUp, const V(0, -4, 126), const V(8, -16, -56), forward: 12),
        low(-50),
      ),
    );
  }),
  'one-leg-side-hop': Picture(Eye(10, 9), (s) {
    _hurdle(s, 0, across: false);
    Pose low(double x) => _moved(
      stand(
        _runFront,
        down: 20,
        back: 14,
        forward: 26,
        nod: -14,
        rightLeg: const Leg(V(4, 0, ankleHeight)),
        leftLeg: const Leg(V(-9, -30, 34), toes: V(0, 0.5, -1)),
      ),
      V(x, 0, 0),
    );
    s.man(
      s.pick(
        low(48),
        _air(
          _swungUp,
          const V(0, -4, 124),
          const V(6, -10, -62),
          forward: 12,
          leftFeet: const V(-9, -34, -50),
        ),
        low(-48),
      ),
    );
  }),
  'skipping': Picture(Eye(60, 9), (s) {
    s.man(
      s.pick(
        _air(
          _runBack,
          const V(0, 0, 104),
          const V(9, 30, -36),
          forward: 4,
          leftFeet: const V(-8, -8, -84),
          left: _runFront.mirrored,
        ),
        stand(
          _runFront,
          left: _runBack.mirrored,
          down: 4,
          forward: 5,
          rightLeg: const Leg(V(9, 6, ankleHeight)),
          leftLeg: const Leg(V(-9, -20, 20), toes: V(0, 1, -0.7)),
        ),
        _air(
          _runFront,
          const V(0, 0, 104),
          const V(8, -8, -84),
          forward: 4,
          leftFeet: const V(-9, 30, -36),
          left: _runBack.mirrored,
        ),
      ),
    );
  }),
  'bound': Picture(Eye(66, 9), (s) {
    s.man(
      s.pick(
        _air(
          _runBack,
          const V(0, 0, 106),
          const V(9, 32, -40),
          forward: 14,
          leftFeet: const V(-8, -52, -62),
          left: _runFront.mirrored,
        ),
        stand(
          _runFront,
          left: _runBack.mirrored,
          down: 10,
          forward: 14,
          rightLeg: const Leg(V(9, 14, ankleHeight)),
          leftLeg: const Leg(V(-9, -40, 30), toes: V(0, 0.5, -1)),
        ),
        _air(
          _runFront,
          const V(0, 0, 106),
          const V(8, -52, -62),
          forward: 14,
          leftFeet: const V(-9, 32, -40),
          left: _runBack.mirrored,
        ),
      ),
    );
  }),
  'run': Picture(Eye(66, 9), (s) {
    s.man(
      s.pick(
        _air(
          _runBack,
          const V(0, 0, 93),
          const V(9, 36, -52),
          forward: 9,
          leftFeet: const V(-8, -44, -68),
          left: _runFront.mirrored,
        ),
        stand(
          _runFront,
          left: _runBack.mirrored,
          down: 5,
          forward: 9,
          rightLeg: const Leg(V(9, 8, ankleHeight)),
          leftLeg: const Leg(V(-9, -34, 44), toes: V(0, 0, -1)),
        ),
        _air(
          _runFront,
          const V(0, 0, 93),
          const V(8, -44, -68),
          forward: 9,
          leftFeet: const V(-9, 36, -52),
          left: _runBack.mirrored,
        ),
      ),
    );
  }),
  'wall-drive': Picture(Eye(66, 9), (s) {
    s.box(const V(0, 66, 95), const V(110, 10, 190));
    const hands = Arm(
      V(17, 58, 134),
      elbow: V(0.6, -0.4, -1),
      hand: Hand.flat,
      fingers: V.up,
    );
    const up = Leg(V(9, 0, 54), toes: V(0, 1, 0)),
        down = Leg(V(9, -52, 14), toes: V(0, 1, -0.8));
    final p = stand(hands, down: 6, back: 14, forward: 26, nod: -8);
    s.man(
      Pose(
        hips: p.hips,
        up: p.up,
        front: p.front,
        nod: p.nod,
        right: hands,
        rightLeg: s.pick(up, down, down),
        leftLeg: s.pick(down, down, up).mirrored,
      ),
    );
  }),
  'skating': Picture(Eye(38, 9), (s) {
    final x = s.pick(1.0, 0.0, -1.0);
    const glide = Leg(V(8, 8, 11)),
        push = Leg(V(52, -34, 18), toes: V(0.7, 1, -0.2), knee: V(0.6, 1, 0));
    const near = Leg(V(12, -4, 13));
    s.man(
      stand(
        x > 0 ? _runFront : _runBack,
        left: (x > 0 ? _runBack : _runFront).mirrored,
        down: 24,
        back: 18,
        forward: 42,
        nod: -24,
        rightLeg: x > 0 ? push : (x < 0 ? glide : near),
        leftLeg: (x > 0 ? glide : (x < 0 ? push : near)).mirrored,
      ),
    );
    const boot = V(0, 6, -9);
    for (final f
        in x > 0
            ? [push.ankle, glide.mirrored.ankle]
            : (x < 0
                  ? [glide.ankle, push.mirrored.ankle]
                  : [near.ankle, near.mirrored.ankle])) {
      for (final k in [-6.0, 0.0, 6.0, 12.0]) {
        s.solids.add(
          Rod(
            600 + s.solids.length,
            f + boot + V(-1.4, k - 3, 0),
            f + boot + V(1.4, k - 3, 0),
            2.8,
          ),
        );
      }
    }
  }),

  // ---- Medicine ball
  'ball-chest-pass': Picture(Eye(56, 9), (s) {
    final at = s.pick(
      const V(0, 24, 126),
      const V(0, 56, 132),
      const V(0, 104, 134),
    );
    final (r, l) = _onBall(s.pick(at, at, const V(0, 66, 134)));
    s
      ..man(
        stand(
          r,
          left: l,
          down: s.pick(10, 7, 6),
          forward: s.pick(4, 10, 14),
          feet: 14,
          rightLeg: const Leg(V(12, 20, ankleHeight)),
          leftLeg: const Leg(V(-12, -28, 11), toes: V(0, 1, -0.3)),
        ),
      )
      ..ball(at, 13);
  }),
  'kneeling-chest-push': Picture(Eye(56, 9), (s) {
    final at = s.pick(
      const V(0, 26, 78),
      const V(0, 62, 88),
      const V(0, 116, 92),
    );
    final (r, l) = _onBall(s.pick(at, at, const V(0, 76, 88)));
    s
      ..man(
        Pose(
          hips: V(0, s.pick(-20, 0, 8), s.pick(40, 50, 49)),
          up: lean(s.pick(16, 10, 22)),
          front: lean(s.pick(106, 100, 112)),
          right: r,
          left: l,
          nod: -6,
          rightLeg: const Leg(V(13, -42, 5), toes: V(0, -1, -0.05)),
        ),
      )
      ..ball(at, 13);
  }),
  'three-point-chest-push': Picture(Eye(58, 9), (s) {
    final at = s.pick(
      const V(0, 74, 13),
      const V(0, 52, 112),
      const V(0, 122, 126),
    );
    final (r, l) = _onBall(
      s.pick(const V(0, 40, 110), const V(0, 52, 112), const V(0, 82, 124)),
    );
    s
      ..man(
        s.pick(
          stand(
            const Arm(
              V(14, 28, 5),
              elbow: V(1, -0.4, 0),
              hand: Hand.flat,
              fingers: V.front,
            ),
            left: const Arm.chest(
              V(-24, -8, 0),
              elbow: V(-0.6, -1, 0.3),
              hand: Hand.relaxed,
            ),
            down: 46,
            back: 32,
            forward: 76,
            nod: -24,
            rightLeg: const Leg(V(12, -30, 14), toes: V(0, 1, -0.6)),
            leftLeg: const Leg(V(-12, 0, ankleHeight)),
          ),
          stand(
            r,
            left: l,
            down: 18,
            back: 8,
            forward: 28,
            nod: -8,
            rightLeg: const Leg(V(12, 30, ankleHeight)),
            leftLeg: const Leg(V(-12, -34, 14), toes: V(0, 1, -0.6)),
          ),
          stand(
            r,
            left: l,
            down: 14,
            back: -10,
            forward: 26,
            nod: -8,
            rightLeg: const Leg(V(12, 36, ankleHeight)),
            leftLeg: const Leg(V(-12, -44, 16), toes: V(0, 1, -0.9)),
          ),
        ),
      )
      ..ball(at, 13);
  }),
  'ball-slam': Picture(Eye(52, 9), (s) {
    final at = s.pick(
      const V(0, 18, 122),
      const V(0, 0, 211),
      const V(0, 52, 13),
    );
    final (r, l) = _onBall(
      s.pick(at, at, const V(0, 42, 50)),
      fingers: s.pick(V.front, V.up, const V(0, 0.4, -1)),
      elbow: const V(1, 0, -0.4),
    );
    s
      ..man(
        s.pick(
          stand(r, left: l, down: 6),
          stand(r, left: l, heels: 7),
          stand(r, left: l, down: 28, back: 26, forward: 56, nod: -10),
        ),
      )
      ..ball(at, 13);
  }),
  'one-arm-ball-slam': Picture(Eye(46, 9), (s) {
    final at = s.pick(
      const V(30, 24, 116),
      const V(24, -6, 210),
      const V(-6, 58, 13),
    );
    final hand = s.pick(
      const V(30, 16, 104),
      const V(24, -8, 195),
      const V(2, 46, 50),
    );
    const legs = Leg(V(14, -26, 12), toes: V(0.2, 1, -0.3)),
        front = Leg(V(-13, 22, ankleHeight));
    s
      ..man(
        s.pick(
          stand(
            Arm(
              hand,
              elbow: const V(0.6, -1, -0.4),
              hand: Hand.flat,
              fingers: const V(-0.1, 1, 0.3),
            ),
            left: idle,
            down: 8,
            rightLeg: legs,
            leftLeg: front,
          ),
          stand(
            Arm(hand, elbow: const V(1, 0, 0), hand: Hand.flat, fingers: V.up),
            left: idle,
            down: 3,
            twist: 14,
            rightLeg: legs,
            leftLeg: front,
          ),
          stand(
            Arm(
              hand,
              elbow: const V(1, -0.4, 0),
              hand: Hand.flat,
              fingers: const V(-0.2, 0.4, -1),
            ),
            left: idle,
            down: 26,
            back: 14,
            forward: 52,
            twist: -14,
            nod: -8,
            rightLeg: legs,
            leftLeg: front,
          ),
        ),
      )
      ..ball(at, 13);
  }),
  'overhead-throw': Picture(Eye(62, 9), (s) {
    final at = s.pick(
      const V(0, -38, 178),
      const V(0, 12, 203),
      const V(0, 96, 178),
    );
    final (r, l) = _onBall(
      s.pick(at, at, const V(0, 58, 170)),
      fingers: s.pick(const V(0, -0.6, 0.4), V.up, V.front),
      elbow: s.pick(
        const V(0.5, 1, 1),
        const V(1, 0.3, 0),
        const V(1, -0.2, -0.5),
      ),
    );
    s
      ..man(
        stand(
          r,
          left: l,
          down: s.pick(9, 2, 5),
          forward: s.pick(-14, 2, 16),
          back: s.pick(-8, 0, 0),
          feet: 14,
        ),
      )
      ..ball(at, 13);
  }),
  'scoop-throw': Picture(Eye(56, 9), (s) {
    final at = s.pick(
      const V(0, 22, 30),
      const V(0, 62, 112),
      const V(0, 30, 246),
    );
    final (r, l) = _onBall(
      s.pick(at, at, const V(0, 10, 216)),
      fingers: s.pick(const V(0, 0.6, -1), V.front, V.up),
      elbow: const V(1, -0.2, 0),
    );
    s
      ..man(
        s.pick(
          stand(
            r,
            left: l,
            down: 36,
            back: 28,
            forward: 48,
            nod: -24,
            feet: 18,
          ),
          stand(r, left: l, down: 6, forward: 6),
          stand(r, left: l, heels: 12, forward: -4),
        ),
      )
      ..ball(at, 13);
  }),
  'backward-throw': Picture(Eye(56, 9), (s) {
    final at = s.pick(
      const V(0, 18, 34),
      const V(0, 40, 176),
      const V(0, -78, 226),
    );
    final (r, l) = _onBall(
      s.pick(at, at, const V(0, -16, 212)),
      fingers: s.pick(const V(0, 0.6, -1), const V(0, 0.6, 1), V.up),
      elbow: const V(1, 0.2, 0),
    );
    s
      ..man(
        s.pick(
          stand(
            r,
            left: l,
            down: 34,
            back: 28,
            forward: 48,
            nod: -22,
            feet: 18,
          ),
          stand(r, left: l, down: 2, forward: -2),
          stand(r, left: l, heels: 7, forward: -14, back: -8),
        ),
      )
      ..ball(at, 13);
  }),
  'ball-full-twist': Picture(Eye(20, 10), (s) {
    final x = s.pick(1.0, 0.0, -1.0);
    final at = V(48 * x, 50 - 38 * x * x, 118);
    final (r, l) = _onBall(at, fingers: V(0.8 * x, 1 - 0.7 * x * x, 0));
    s
      ..man(stand(r, left: l, twist: 56 * x, down: 9, feet: 19))
      ..ball(at + V(6 * x, 0, 0), 13);
  }),
  'supine-chest-throw': Picture(Eye(62, 14), (s) {
    final at = s.pick(
      const V(0, -44, 38),
      const V(0, -44, 74),
      const V(0, -44, 128),
    );
    final (r, l) = _onBall(at, fingers: V.up);
    final arms = s.t < 1
        ? (
            Arm(
              at + const V(10, 0, -9),
              elbow: r.elbow,
              hand: Hand.flat,
              fingers: const V(0, 0.2, 1),
            ),
            Arm(
              at + const V(-10, 0, -9),
              elbow: l.elbow,
              hand: Hand.flat,
              fingers: const V(0, 0.2, 1),
            ),
          )
        : (
            const Arm(
              V(10, -44, 67),
              hand: Hand.flat,
              elbow: V(1, 0, -0.4),
              fingers: V.up,
            ),
            const Arm(
              V(-10, -44, 67),
              hand: Hand.flat,
              elbow: V(-1, 0, -0.4),
              fingers: V.up,
            ),
          );
    s
      ..man(supine(arms.$1, left: arms.$2, rightLeg: planted()))
      ..ball(at, 13);
  }),
  for (final one in [true, false])
    'supine-overhead-throw-${one ? 'one' : 'two'}': Picture(Eye(64, 14), (s) {
      final at = s.pick(
        V(one ? 20 : 0, -122, 14),
        V(one ? 20 : 0, -66, 78),
        V(one ? 14 : 0, 40, 96),
      );
      final hand = s.pick(
        V(one ? 20 : 0, -101, 13),
        V(one ? 20 : 0, -58, 66),
        V(one ? 16 : 0, 0, 54),
      );
      final d = s.pick(
        const V(0, -1, 0),
        const V(0, -0.3, 1),
        const V(0, 1, 0.6),
      );
      s
        ..man(
          supine(
            Arm(
              hand + V(one ? 0 : 9, 0, 0),
              elbow: const V(1, 0.4, 0),
              hand: Hand.flat,
              fingers: d,
            ),
            left: one
                ? _besideLeft
                : Arm(
                    hand - const V(9, 0, 0),
                    elbow: const V(-1, 0.4, 0),
                    hand: Hand.flat,
                    fingers: d,
                  ),
            rightLeg: planted(),
          ),
        )
        ..ball(at, 13);
    }),

  // ---- Strongman and sleds
  'sled-push': Picture(Eye(58, 9), (s) {
    _sled(s, 96);
    s.man(
      _drive(
        s.pick(1, 0, -1),
        const Arm(V(20, 62, 92), elbow: V(0.8, -0.4, -1), bar: V.up),
      ),
    );
  }),
  'sled-drag-backward': Picture(Eye(66, 9), (s) {
    _sled(s, 190, handles: false);
    final x = s.pick(1.0, 0.0, -1.0);
    final f = s.man(
      _walk(
        x,
        const Arm.reach(V(-6, 54, -32), elbow: V(1, -0.4, -0.4), bar: V.up),
        forward: -16,
        down: 14,
      ),
    );
    s
      ..cable(f.rightFist, const V(0, 150, 8))
      ..cable(f.leftFist, const V(0, 150, 8));
  }),
  'sled-drag-harness': Picture(Eye(66, 9), (s) {
    _sled(s, -190, handles: false);
    final x = s.pick(1.0, 0.0, -1.0);
    final f = s.man(
      _walk(
        x,
        x > 0 ? _runBack : _runFront,
        left: (x > 0 ? _runFront : _runBack).mirrored,
        forward: 24,
        down: 13,
      ),
    );
    s
      ..cable(f.chest(9, -11, 26), const V(0, -138, 8))
      ..cable(f.chest(-9, -11, 26), const V(0, -138, 8));
  }),
  'sled-bear-crawl': Picture(Eye(62, 12), (s) {
    _sled(s, -200, handles: false);
    final x = s.pick(1.0, 0.0, -1.0);
    final f = s.man(
      prone(
        Arm(
          V(17, 50 + 14 * x, 4),
          elbow: const V(0.6, -1, 0),
          hand: Hand.flat,
          fingers: V.front,
        ),
        left: Arm(
          V(-17, 50 - 14 * x, 4),
          elbow: const V(-0.6, -1, 0),
          hand: Hand.flat,
          fingers: V.front,
        ),
        hips: const V(0, 0, 66),
        tilt: -4,
        nod: -18,
        rightLeg: Leg(
          V(11, -26 - 18 * x, 13),
          toes: const V(0, 1, -0.7),
          knee: V.front,
        ),
        leftLeg: Leg(
          V(-11, -26 + 18 * x, 13),
          toes: const V(0, 1, -0.7),
          knee: V.front,
        ),
      ),
    );
    s.cable(f.hip(0, -10, 2), const V(0, -148, 8));
  }),
  'sled-row': Picture(Eye(66, 9), (s) {
    _sled(s, 190, handles: false);
    final f = s.man(
      stand(
        s.pick(
          const Arm.reach(V(-4, 56, -32), bar: V.up),
          const Arm.chest(V(14, 34, 12), bar: V.up),
          const Arm.chest(V(22, 10, 6), bar: V.up),
        ),
        down: 15,
        back: 14,
        forward: 18,
        nod: -8,
        feet: 14,
      ),
    );
    s
      ..cable(f.rightFist, const V(0, 150, 8))
      ..cable(f.leftFist, const V(0, 150, 8));
  }),
  'sled-reverse-flye': Picture(Eye(50, 9), (s) {
    _sled(s, 190, handles: false);
    final f = s.man(
      stand(
        s.pick(
          const Arm.reach(V(-6, 58, -28), bar: V.up),
          const Arm.reach(V(38, 46, -14), bar: V.up, elbow: V(0.4, -1, 0)),
          const Arm.reach(V(62, 6, 6), bar: V.up, elbow: V(0.2, -1, 0)),
        ),
        down: 13,
        back: 12,
        forward: 14,
        nod: -6,
        feet: 14,
      ),
    );
    s
      ..cable(f.rightFist, const V(0, 150, 8))
      ..cable(f.leftFist, const V(0, 150, 8));
  }),
  'sled-triceps-extension': Picture(Eye(66, 9), (s) {
    _sled(s, -190, handles: false);
    final f = s.man(
      stand(
        s.pick(
          const Arm.chest(V(6, -20, 58), elbow: V(0.4, 1, 1), bar: V.up),
          const Arm.chest(V(6, 8, 84), elbow: V(0.4, 1, 1), bar: V.up),
          const Arm.chest(V(7, 42, 78), elbow: V(0.4, 1, 1), bar: V.right),
        ),
        down: 9,
        forward: 20,
        back: 4,
        rightLeg: const Leg(V(11, 26, ankleHeight)),
        leftLeg: const Leg(V(-11, -28, 12), toes: V(0, 1, -0.4)),
      ),
    );
    s
      ..cable(f.rightFist, const V(0, -138, 8))
      ..cable(f.leftFist, const V(0, -138, 8));
  }),
  'sled-press-drag': Picture(Eye(66, 9), (s) {
    _sled(s, -190, handles: false);
    final f = s.man(
      _walk(
        s.pick(1, 0, -1),
        s.pick(
          const Arm.chest(V(25, 14, 26), elbow: V(1, -0.6, -0.5)),
          const Arm.chest(V(22, 40, 28), elbow: V(1, -0.6, -0.5)),
          const Arm.chest(V(16, 62, 30), elbow: V(1, -0.6, -0.5)),
        ),
        forward: 20,
        down: 12,
      ),
    );
    s
      ..cable(f.rightFist, const V(0, -138, 8))
      ..cable(f.leftFist, const V(0, -138, 8));
  }),
  'sled-overhead-walk': Picture(Eye(66, 9), (s) {
    _sled(s, 190, handles: false);
    final f = s.man(
      _walk(
        s.pick(1, 0, -1),
        const Arm.reach(V(2, 14, 62), elbow: V(1, 0, 0)),
        forward: -6,
        down: 10,
      ),
    );
    s
      ..cable(f.rightFist, const V(0, 150, 8))
      ..cable(f.leftFist, const V(0, 150, 8));
  }),
  'tire-flip': Picture(Eye(64, 9), (s) {
    // The tyre turns over its far edge.
    final a = s.pick(0.0, 42.0, 82.0) * pi / 180;
    const pivot = V(0, 150, 0);
    final along = V(0, -cos(a), sin(a)), up = V(0, sin(a), cos(a));
    final centre = pivot + along * 56 + up * 15;
    s
      ..solids.add(Rod(500, centre - up * 14, centre + up * 14, 56, edge: 6))
      ..solids.add(Rod(501, centre + up * 10, centre + up * 15, 30, edge: 1))
      ..solids.add(Rod(502, centre + up * 12, centre + up * 16, 24, edge: 1));
    final edge = pivot + along * 113;
    s.man(
      s.pick(
        stand(
          const Arm(V(20, 38, 9), elbow: V(1, -0.6, 0)),
          down: 46,
          back: 14,
          forward: 62,
          nod: -26,
          feet: 18,
        ),
        _moved(
          stand(
            Arm(
              edge + V(20, -8, 0) - const V(0, 0, 4),
              elbow: const V(1, -0.4, -0.4),
            ),
            down: 26,
            back: 0,
            forward: 32,
            nod: -14,
            rightLeg: const Leg(V(12, 24, ankleHeight)),
            leftLeg: const Leg(V(-12, -34, 14), toes: V(0, 1, -0.6)),
          ),
          const V(0, 0, 0),
        ),
        _moved(
          stand(
            Arm(
              V(20, 122, 104),
              elbow: const V(0.8, -0.4, -1),
              hand: Hand.flat,
              fingers: V.up,
            ),
            down: 12,
            forward: 24,
            nod: -8,
            rightLeg: const Leg(V(12, 28, ankleHeight)),
            leftLeg: const Leg(V(-12, -34, 14), toes: V(0, 1, -0.6)),
          ),
          const V(0, 58, 0),
        ),
      ),
    );
  }),
  'sledgehammer': Picture(Eye(40, 10), (s) {
    s
      ..solids.add(
        Rod(500, const V(0, 104, 1), const V(0, 104, 25), 42, edge: 6),
      )
      ..solids.add(
        Rod(501, const V(0, 104, 20), const V(0, 104, 26), 22, edge: 1),
      );
    const legs = Leg(V(14, -20, 10), toes: V(0.2, 1, -0.2)),
        front = Leg(V(-14, 20, ankleHeight));
    final (a, b, down, forward, twist) = s.pick(
      (const V(26, 22, 118), const V(-6, 30, 96), 8.0, 6.0, 22.0),
      (const V(10, 2, 206), const V(4, 10, 194), 3.0, -2.0, 8.0),
      (const V(4, 62, 70), const V(-2, 46, 72), 20.0, 40.0, -6.0),
    );
    final d = (a - b).unit;
    final head = b + d * 82;
    final across = d.cross(V.right).unit;
    s
      ..man(
        stand(
          Arm(a, elbow: const V(1, -0.2, -0.4), bar: d),
          left: Arm(b, elbow: const V(-1, -0.2, -0.4), bar: d),
          down: down,
          back: down * 0.6,
          forward: forward,
          twist: twist,
          nod: -8,
          rightLeg: legs,
          leftLeg: front,
        ),
      )
      ..rod(b - d * 6, head, 1.7)
      ..solids.add(
        Rod(520, head - across * 11, head + across * 11, 5, edge: 1),
      );
  }),
  'atlas-stone': Picture(Eye(56, 9), (s) {
    s
      ..box(const V(0, 72, 55), const V(66, 46, 6))
      ..box(const V(0, 72, 26), const V(50, 36, 52));
    final at = s.pick(
      const V(0, 16, 22),
      const V(0, 22, 88),
      const V(0, 56, 80),
    );
    final arm = Arm(
      at + const V(23, 4, -5),
      elbow: const V(1, -0.2, 0),
      hand: Hand.flat,
      fingers: const V(-0.8, 0.8, -0.4),
    );
    s
      ..man(
        s.pick(
          stand(arm, down: 45, back: 30, forward: 66, nod: -10, feet: 27),
          stand(arm, down: 22, back: 14, forward: 6, feet: 22),
          stand(arm, down: 9, back: -8, forward: 38, feet: 18),
        ),
      )
      ..ball(at, 22);
  }),
  'sandbag-load': Picture(Eye(56, 9), (s) {
    s
      ..box(const V(0, 72, 55), const V(66, 46, 6))
      ..box(const V(0, 72, 26), const V(50, 36, 52));
    final at = s.pick(
      const V(0, 16, 17),
      const V(0, 22, 96),
      const V(0, 58, 75),
    );
    final arm = Arm(
      at + const V(25, 4, -6),
      elbow: const V(1, -0.2, 0),
      hand: Hand.flat,
      fingers: const V(-0.8, 0.8, -0.4),
    );
    s
      ..man(
        s.pick(
          stand(arm, down: 48, back: 28, forward: 66, nod: -10, feet: 24),
          stand(arm, down: 14, back: 8, forward: 2, feet: 18),
          stand(arm, down: 11, back: -8, forward: 46, feet: 18),
        ),
      )
      ..solids.add(Limb(540, at - V.right * 20, at + V.right * 20, 15, 15));
  }),
  'keg-load': Picture(Eye(56, 9), (s) {
    s
      ..box(const V(0, 72, 55), const V(66, 46, 6))
      ..box(const V(0, 72, 26), const V(50, 36, 52));
    final at = s.pick(
      const V(0, 16, 18),
      const V(0, 24, 96),
      const V(0, 60, 77),
    );
    final arm = Arm(
      at + const V(27, 2, -4),
      elbow: const V(1, -0.2, 0),
      hand: Hand.flat,
      fingers: const V(-0.8, 0.8, -0.4),
    );
    s
      ..man(
        s.pick(
          stand(arm, down: 46, back: 28, forward: 66, nod: -10, feet: 27),
          stand(arm, down: 14, back: 8, forward: 2, feet: 18),
          stand(arm, down: 11, back: -8, forward: 44, feet: 18),
        ),
      )
      ..solids.add(Rod(540, at - V.right * 27, at + V.right * 27, 18, edge: 3))
      ..solids.add(Rod(541, at - V.right * 14, at - V.right * 11, 19, edge: 1))
      ..solids.add(Rod(542, at + V.right * 11, at + V.right * 14, 19, edge: 1));
  }),
  'log-lift': Picture(Eye(35, 9), (s) {
    const grip = Arm.chest(V(24, 18, 34), elbow: V(0.4, 1, -0.2), bar: V.front);
    final f = s.man(
      s.pick(
        stand(
          const Arm(V(24, 16, 30), elbow: V(1, -0.2, 0), bar: V.front),
          down: 40,
          back: 28,
          forward: 50,
          nod: -24,
          feet: 17,
        ),
        stand(grip, down: 8, forward: -6, back: -2),
        stand(const Arm.chest(V(24, 2, 98), elbow: V(1, 0, -1), bar: V.front)),
      ),
    );
    final at = f.mid;
    s
      ..solids.add(Rod(540, at - V.right * 50, at + V.right * 50, 13, edge: 1))
      ..barbell(at, half: 80, plate: 19);
  }),
  'yoke-walk': Picture(Eye(34, 9), (s) {
    final f = s.man(
      _walk(
        s.pick(1, 0, -1),
        const Arm(V(50, -4, 128), elbow: V(0.4, -0.6, -1), bar: V.up),
        down: 6,
      ),
    );
    final z = f.chest(0, -13, 34).z;
    s.post(V(-58, -14, z), V(58, -14, z), 6);
    for (final m in [1.0, -1.0]) {
      s
        ..post(V(54 * m, -10, 12), V(54 * m, -10, 178), 6)
        ..post(V(54 * m, -46, 12), V(54 * m, 28, 12), 5)
        ..disc(V(61 * m, 12, 30), V.right, r: 17)
        ..disc(V(61 * m, -30, 30), V.right, r: 17);
    }
  }),
  'frame-carry': Picture(Eye(38, 10), (s) {
    final f = s.man(
      _walk(
        s.pick(1, 0, -1),
        const Arm.reach(V(12, 4, -61), elbow: V(1, -0.6, 0), bar: V.front),
      ),
    );
    final z = f.rightFist.z;
    for (final m in [1.0, -1.0]) {
      s
        ..rod(V(30 * m, -80, z), V(30 * m, 74, z), 2)
        ..disc(V(38 * m, -62, z), V.right, r: 17);
    }
    s
      ..post(V(-32, -80, z), V(32, -80, z))
      ..post(V(-32, 74, z), V(32, 74, z));
  }),
  'frame-deadlift': Picture(Eye(38, 10), (s) {
    final f = s.man(
      s.pick(
        stand(
          const Arm(V(30, 2, 34), elbow: V(1, -0.6, 0), bar: V.front),
          down: 42,
          back: 24,
          forward: 40,
          nod: -20,
          feet: 14,
        ),
        stand(
          const Arm(V(30, 2, 58), elbow: V(1, -0.6, 0), bar: V.front),
          down: 20,
          back: 14,
          forward: 24,
          nod: -12,
          feet: 14,
        ),
        stand(
          const Arm.reach(V(12, 4, -61), elbow: V(1, -0.6, 0), bar: V.front),
        ),
      ),
    );
    final z = f.rightFist.z;
    for (final m in [1.0, -1.0]) {
      s
        ..rod(V(30 * m, -80, z), V(30 * m, 74, z), 2)
        ..disc(V(38 * m, -62, z), V.right, r: 17);
    }
    s
      ..post(V(-32, -80, z), V(32, -80, z))
      ..post(V(-32, 74, z), V(32, 74, z));
  }),
  'circus-bell': Picture(Eye(24, 9), (s) {
    final f = s.man(
      s.pick(
        stand(
          const Arm(V(4, 14, 24), elbow: V(1, -0.2, 0)),
          down: 42,
          back: 26,
          forward: 48,
          nod: -22,
          feet: 24,
        ),
        stand(
          const Arm.chest(V(24, 8, 42), elbow: V(0.5, 0.4, -1)),
          left: const Arm.chest(V(-28, 4, -27), hand: Hand.relaxed),
          down: 8,
          back: 3,
        ),
        stand(
          const Arm.chest(V(20, 0, 99), elbow: V(1, 0, -1)),
          left: const Arm.chest(V(-50, 8, 6), hand: Hand.relaxed),
          feet: 16,
        ),
      ),
    );
    final at = s.t == 0 ? f.mid : f.rightFist;
    s.solids
      ..add(Rod(560, at - V.right * 12, at + V.right * 12, 2.2))
      ..add(
        Egg(
          561,
          at - V.right * 20,
          along: V.right,
          front: V.up,
          r1: 13,
          r2: 14,
          r3: 14,
        ),
      )
      ..add(
        Egg(
          562,
          at + V.right * 20,
          along: V.right,
          front: V.up,
          r1: 13,
          r2: 14,
          r3: 14,
        ),
      );
  }),
  'crucifix-hold': Picture(Eye(18, 8), (s) {
    s.dumbbells(
      s.man(
        stand(
          const Arm.reach(V(63, 4, 1), elbow: V(0, -1, -0.3), bar: V.front),
          feet: 16,
        ),
      ),
    );
  }, frames: 1),

  // ---- Bikes
  'recumbent-bike': Picture(Eye(66, 10), (s) => _bike(s, recumbent: true)),
  'bike': Picture(Eye(68, 9), (s) => _bike(s, recumbent: false)),
};

const _besideLeft = Arm(
  V(-27, 4, 4),
  elbow: V(-1, -0.6, 0),
  hand: Hand.flat,
  fingers: V(-0.05, 1, 0),
);

void _bike(Stage s, {required bool recumbent}) {
  final a = (recumbent ? 20 : 60) - s.t * 240;
  final axle = recumbent ? const V(0, 72, 44) : const V(0, 24, 30);
  V pedal(double m) {
    final r = (a + (m > 0 ? 0 : 180)) * pi / 180;
    return axle + V(11 * m, 16 * cos(r), 16 * sin(r));
  }

  Leg leg(double m) => Leg(
    pedal(m) + (recumbent ? const V(0, -9, 7) : const V(0, -9, 8)),
    toes: recumbent ? const V(0, 0.6, 1) : const V(0, 1, -0.2),
    knee: recumbent ? V.up : V.front,
  );
  if (recumbent) {
    s
      ..pad(const V(0, -14, 44), const V(0, -36, 104), V.front, width: 36)
      ..pad(const V(0, -14, 42), const V(0, 20, 45), V.up, width: 36)
      ..post(const V(0, 0, 6), const V(0, 0, 36), 7)
      ..post(const V(0, -40, 4), const V(0, 110, 4), 7)
      ..post(const V(0, 104, 6), const V(0, 88, 118), 7)
      ..box(const V(0, 84, 122), const V(28, 5, 18), ay: const V(0, 1, 0.5))
      ..rod(const V(-22, 2, 48), const V(22, 2, 48), 1.8)
      ..man(
        Pose(
          hips: const V(0, -2, 53),
          up: lean(-18),
          front: lean(72),
          right: const Arm(V(23, 8, 56), elbow: V(0.8, -1, 0), bar: V.front),
          rightLeg: leg(1),
          leftLeg: leg(-1),
        ),
      );
  } else {
    s
      ..pad(const V(0, -34, 92), const V(0, -8, 93), V.up, width: 20)
      ..post(const V(0, -20, 86), const V(0, 4, 30), 6)
      ..post(const V(0, 4, 32), const V(0, 52, 72), 6)
      ..post(const V(0, 62, 30), const V(0, 46, 112), 6)
      ..rod(const V(-22, 50, 114), const V(22, 50, 114), 1.8)
      ..disc(const V(0, 66, 31), V.right, r: 29, thick: 5)
      ..post(const V(0, -40, 4), const V(0, 92, 4), 6)
      ..post(const V(-22, -40, 3), const V(22, -40, 3))
      ..post(const V(-22, 92, 3), const V(22, 92, 3))
      ..post(const V(0, 12, 6), const V(0, 12, 30), 6)
      ..man(
        Pose(
          hips: const V(0, -18, 103),
          up: lean(38),
          front: lean(128),
          bend: 8,
          nod: -18,
          right: const Arm(V(17, 50, 116), elbow: V(0.8, -0.4, -1)),
          rightLeg: leg(1),
          leftLeg: leg(-1),
        ),
      );
  }
  s.solids.add(
    Rod(
      580,
      axle - V.right * 4,
      axle + V.right * 4,
      recumbent ? 13 : 8,
      edge: 0.6,
    ),
  );
  for (final m in [1.0, -1.0]) {
    final p = pedal(m);
    s
      ..rod(V(6 * m, axle.y, axle.z), V(6 * m, p.y, p.z), 1.6)
      ..box(
        p,
        const V(10, 9, 2.4),
        ay: recumbent ? const V(0, 0.6, 1) : V.front,
      );
  }
}
