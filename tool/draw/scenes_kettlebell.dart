import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'scenes_dumbbell.dart' show bentOver, idle;
import 'solids.dart';
import 'stage.dart';

// Where the bell is from the hand: on the forearm at the chest, behind the
// forearm overhead, or hanging.
const _onArm = V(0.75, 0.2, -0.65),
    _behind = V(0.5, -0.65, -0.55),
    _down = V(0, 0, -1);

/// An arm with a kettlebell, and where the bell is.
typedef _Hold = (Arm arm, V bell);

const _Hold _racked = (
  Arm.chest(V(12, 13, 30), elbow: V(0.35, -0.1, -1), bar: V(0.4, 1, 0)),
  _onArm,
);
const _Hold _halfway = (Arm.chest(V(29, 6, 62), elbow: V(1, 0.1, -1)), _behind);
const _Hold _up = (Arm.chest(V(18, -1, 100), elbow: V(1, 0, -1)), _behind);
const _Hold _hanging = (
  Arm.reach(V(3, 5, -63), elbow: V(0.6, -1, 0), bar: V.front),
  _down,
);
const _Hold _pulled = (Arm.chest(V(19, 17, 13), elbow: V(1, -0.3, 0.8)), _down);
const _Hold _high = (
  Arm.chest(V(24, 20, 44), elbow: V(1, -0.5, 0.3)),
  V(0, 0.8, -0.3),
);

typedef _Body = Pose Function(Arm right, Arm? left);

Pose _tall(Arm r, Arm? l) => stand(r, left: l, feet: 14);
Pose _toes(Arm r, Arm? l) => stand(r, left: l, heels: 7, feet: 14, forward: 2);
Pose _dip(Arm r, Arm? l) =>
    stand(r, left: l, down: 12, back: 5, forward: 6, feet: 15, nod: -4);
Pose _soft(Arm r, Arm? l) =>
    stand(r, left: l, down: 9, back: 3, forward: 2, feet: 16);
Pose _floor(Arm r, Arm? l) => stand(
  r,
  left: l,
  down: 38,
  back: 28,
  forward: 50,
  nod: -24,
  feet: 17,
  toes: 0.5,
);
Pose _swing(Arm r, Arm? l) => stand(
  r,
  left: l,
  down: 16,
  back: 26,
  forward: 54,
  nod: -18,
  feet: 18,
  toes: 0.45,
);
Pose _squat(Arm r, Arm? l) => stand(
  r,
  left: l,
  down: 46,
  back: 22,
  forward: 22,
  nod: -12,
  feet: 18,
  toes: 0.5,
);
Pose _split(Arm r, Arm? l) => stand(
  r,
  left: l,
  down: 18,
  forward: 2,
  rightLeg: const Leg(
    V(-0.0 + 11, -44, 14),
    toes: V(0.1, 1, -0.6),
    knee: V(0, 1, -0.5),
  ),
  leftLeg: const Leg(V(-11, 30, ankleHeight), toes: V(-0.1, 1, 0)),
);

const _Hold _fromFloor = (Arm(V(5, 12, 29), elbow: V(1, -0.3, 0)), _down);
const _Hold _fromFloorTwo = (Arm(V(12.5, 12, 29), elbow: V(1, -0.3, 0)), _down);
const _Hold _back = (
  Arm.reach(V(-12, -26, -56), elbow: V(1, -0.2, 0)),
  V(0, -0.75, -0.65),
);
const _Hold _backTwo = (
  Arm.reach(V(-5, -26, -57), elbow: V(1, -0.2, 0)),
  V(0, -0.75, -0.65),
);

const _balance = Arm.chest(
  V(-50, 14, 0),
  elbow: V(-1, -0.6, 0),
  hand: Hand.relaxed,
);

/// Three positions with one kettlebell in the right hand, or one in each when
/// [two]. [left] says what the left one does if it is not the same.
Picture _bells(
  (_Body, _Hold) a,
  (_Body, _Hold) b,
  (_Body, _Hold) c, {
  bool two = false,
  (_Hold, _Hold, _Hold)? left,
  Eye? eye,
}) => Picture(eye ?? Eye(30, 9), (s) {
  final (body, (arm, bell)) = s.pick(a, b, c);
  final other = left == null ? (arm, bell) : s.pick(left.$1, left.$2, left.$3);
  final low = body == _floor || body == _swing;
  final f = s.man(
    body(
      arm,
      two || left != null ? other.$1.mirrored : (low ? _balance : idle),
    ),
  );
  s.kettlebell(f.rightFist, down: bell, bar: arm.bar);
  if (two || left != null) {
    s.kettlebell(
      f.leftFist,
      down: other.$2.mirrored,
      bar: other.$1.bar.mirrored,
    );
  }
});

/// Lying on the floor with one leg bent.
Pose _onFloor(Arm right, {Arm? left, bool legOver = false}) => supine(
  right,
  left:
      left ??
      const Arm(
        V(-66, -34, 5),
        elbow: V(-1, 0, 0),
        hand: Hand.flat,
        fingers: V(-1, 0.1, 0),
      ),
  rightLeg: legOver
      ? const Leg(V(-24, 40, 10), knee: V(-0.2, 0.2, 1), toes: V(-0.3, 1, 0.2))
      : planted(y: 46),
  leftLeg: straight(-1, x: -12),
);

/// The body leans over to its left with the right arm straight up.
Pose _windmill(double a, {Arm? left}) {
  final r = a * pi / 180;
  final up = V(-sin(r), 0.12 * sin(r), cos(r));
  return Pose(
    hips: V(9 * sin(r), -10 * sin(r), hipHeight - 5 - 3 * sin(r)),
    up: up,
    front: V.front,
    twist: a * 0.12,
    right: const Arm.reach(V(0, 0, 65), elbow: V(1, 0, 0)),
    left:
        left ??
        Arm(
          const V(-26, 8, 82).lerp(const V(-30, 12, 22), sin(r)),
          elbow: const V(-0.4, 0.3, -1),
          hand: Hand.relaxed,
        ),
    rightLeg: const Leg(V(24, -4, ankleHeight), toes: V(-0.2, 1, 0)),
    leftLeg: const Leg(V(-27, 6, ankleHeight), toes: V(-0.8, 1, 0)),
  );
}

/// Holding the handle by its sides in both hands, the bell up or down.
Pose _horns(
  Pose Function(Arm, Arm?) body,
  V at, {
  V elbow = const V(0.8, 0.2, -1),
}) => body(
  Arm.chest(at + const V(5, 0, 0), elbow: elbow, bar: V.up),
  Arm.chest(at - const V(5, 0, 0), elbow: elbow.mirrored, bar: V.up),
);

final kettlebellPictures = <String, Picture>{
  'kb-clean': _bells((_floor, _fromFloor), (_toes, _pulled), (_tall, _racked)),
  'kb-hang-clean': _bells((_swing, _back), (_toes, _pulled), (_tall, _racked)),
  'kb-clean-two': _bells((_floor, _fromFloorTwo), (_toes, _pulled), (
    _tall,
    _racked,
  ), two: true),
  'kb-clean-alternating': _bells(
    (_swing, _backTwo),
    (_tall, _racked),
    (_tall, _hanging),
    left: (_backTwo, _hanging, _racked),
  ),
  'kb-bottoms-up-clean': _bells((_swing, _back), (_toes, _pulled), (
    _tall,
    (const Arm.chest(V(19, 15, 36), elbow: V(0.4, -0.1, -1)), V.up),
  )),
  'kb-snatch': _bells((_swing, _back), (_toes, _high), (_soft, _up)),
  'kb-snatch-two': _bells((_swing, _backTwo), (_toes, _high), (
    _soft,
    _up,
  ), two: true),
  'kb-split-snatch': _bells((_swing, _back), (_toes, _high), (_split, _up)),
  'kb-press': _bells((_tall, _racked), (_tall, _halfway), (_tall, _up)),
  'kb-press-two': _bells((_tall, _racked), (_tall, _halfway), (
    _tall,
    _up,
  ), two: true),
  'kb-press-alternating': _bells(
    (_tall, _up),
    (_tall, _racked),
    (_tall, _racked),
    left: (_racked, _racked, _up),
  ),
  'kb-press-seesaw': _bells(
    (_tall, _up),
    (_tall, _halfway),
    (_tall, _racked),
    left: (_racked, _halfway, _up),
  ),
  'kb-push-press': _bells((_tall, _racked), (_dip, _racked), (_tall, _up)),
  'kb-push-press-two': _bells((_tall, _racked), (_dip, _racked), (
    _tall,
    _up,
  ), two: true),
  'kb-jerk': _bells((_tall, _racked), (_dip, _racked), (_soft, _up)),
  'kb-jerk-two': _bells((_tall, _racked), (_dip, _racked), (
    _soft,
    _up,
  ), two: true),
  'kb-split-jerk': _bells((_tall, _racked), (_dip, _racked), (_split, _up)),
  'kb-clean-and-jerk': _bells((_floor, _fromFloor), (_tall, _racked), (
    _soft,
    _up,
  )),
  'kb-arnold-press': _bells(
    (
      _tall,
      (
        const Arm.chest(V(12, 17, 32), elbow: V(0.1, 0.8, -1)),
        const V(0.1, 0.8, -0.6),
      ),
    ),
    (_tall, _halfway),
    (_tall, _up),
  ),
  'kb-front-squat': _bells((_tall, _racked), (_dip, _racked), (
    _squat,
    _racked,
  ), two: true),
  'kb-thruster': _bells((_tall, _racked), (_squat, _racked), (
    _tall,
    _up,
  ), two: true),
  'kb-overhead-squat': _bells((_tall, _up), (_dip, _up), (
    _squat,
    (const Arm.reach(V(4, -2, 65), elbow: V(1, 0, 0)), _behind),
  )),
  'kb-seated-press': Picture(Eye(0, 16), (s) {
    final (arm, bell) = s.pick(_racked, _halfway, _up);
    final f = s.man(
      Pose(
        hips: const V(0, 0, 10.5),
        right: arm,
        left: _balance,
        rightLeg: const Leg(
          V(48, 72, 6),
          knee: V(0, 0, 1),
          toes: V(0.4, 0.4, 1),
        ),
      ),
    );
    s.kettlebell(f.rightFist, down: bell, bar: arm.bar);
  }),
  'kb-sumo-high-pull': Picture(Eye(24, 9), (s) {
    const wide = Leg(
      V(34, 0, ankleHeight),
      toes: V(0.8, 1, 0),
      knee: V(0.9, 1, 0),
    );
    final f = s.man(
      s.pick(
        stand(
          const Arm(V(4, 10, 29), elbow: V(1, -0.2, 0)),
          down: 46,
          back: 18,
          forward: 34,
          nod: -18,
          rightLeg: wide,
        ),
        stand(
          const Arm(V(4, 12, 74), elbow: V(1, -0.2, 0.2)),
          down: 11,
          back: 3,
          forward: 8,
          rightLeg: wide,
        ),
        stand(
          const Arm.chest(V(4, 17, 32), elbow: V(1, 0, 0.7)),
          down: 9,
          rightLeg: wide,
        ),
      ),
    );
    s.kettlebell(f.mid);
  }),
  'kb-pistol-squat': Picture(Eye(62, 9), (s) {
    final d = s.pick(1.0, 26.0, 56.0);
    final f = s.man(
      stand(
        Arm.chest(const V(5, 20, 26), elbow: const V(0.7, -0.1, -1), bar: V.up),
        down: d,
        back: d * 0.36,
        forward: d * 0.5,
        nod: -d * 0.25,
        rightLeg: const Leg(V(5, 2, ankleHeight), toes: V(0.1, 1, 0)),
        leftLeg: s.pick(
          const Leg(V(-10, 30, 18), toes: V(0, 1, 0.3)),
          const Leg(V(-9, 66, 28), toes: V(0, 0.8, 0.8), knee: V(0, 0.4, 1)),
          const Leg(V(-9, 66, 32), toes: V(0, 0.4, 1), knee: V(0, 0, 1)),
        ),
      ),
    );
    s.kettlebell(f.mid);
  }),
  for (final (name, one, other) in [
    ('kb-row', false, true),
    ('kb-row-two', false, false),
    ('kb-row-alternating', true, false),
  ])
    name: Picture(Eye(52, 9), (s) {
      const low = Arm.reach(V(0, 2, -64), bar: V.front),
          mid = Arm.chest(V(20, 27, 13), bar: V.front);
      const top = Arm.chest(V(21, 7, 4), bar: V.front);
      final f = s.man(
        bentOver(
          one ? s.pick(top, low, low) : s.pick(low, mid, top),
          left: other
              ? const Arm(
                  V(-19, 0, 62),
                  elbow: V(-1, -0.4, 0.4),
                  hand: Hand.flat,
                  fingers: V(0.1, 1, -0.6),
                )
              : (one ? s.pick(low, low, top) : s.pick(low, mid, top)).mirrored,
        ),
      );
      s.kettlebell(f.rightFist, bar: V.front);
      if (!other) s.kettlebell(f.leftFist, bar: V.front);
    }),
  'kb-renegade-row': Picture(Eye(58, 14), (s) {
    const down = Arm(V(18, 48, 28), elbow: V(0.4, -1, 0), bar: V.front);
    const top = Arm.chest(V(21, 8, 6), bar: V.front);
    final f = s.man(
      prone(
        s.pick(down, top, down),
        left: s.pick(down, down, top).mirrored,
        hips: const V(0, 0, 56),
        tilt: 26,
        twist: s.pick(0, 6, -6),
        rightLeg: const Leg(
          V(16, -72, 14),
          toes: V(0, 0.45, -1),
          knee: V(0, 0, -1),
        ),
      ),
    );
    s.kettlebells(f);
  }),
  'kb-windmill': Picture(Eye(10, 9), (s) {
    final f = s.man(_windmill(s.pick(4, 42, 78)));
    s.kettlebell(f.rightFist, down: const V(0.3, -0.75, -0.6));
  }),
  'kb-windmill-hand-behind': Picture(Eye(10, 9), (s) {
    final f = s.man(
      _windmill(
        s.pick(4, 42, 78),
        left: const Arm.chest(
          V(-8, -15, 2),
          elbow: V(-1, -0.4, 0),
          hand: Hand.flat,
          fingers: V(1, 0, 0.2),
        ),
      ),
    );
    s.kettlebell(f.rightFist, down: const V(0.3, -0.75, -0.6));
  }),
  'kb-windmill-two': Picture(Eye(10, 9), (s) {
    final a = s.pick(4.0, 40.0, 70.0);
    final f = s.man(
      _windmill(a, left: const Arm.reach(V(-4, 4, -61), elbow: V(-1, 0, 0))),
    );
    s
      ..kettlebell(f.rightFist, down: const V(0.3, -0.75, -0.6))
      ..kettlebell(f.leftFist);
  }),
  'kb-bent-press': Picture(Eye(12, 9), (s) {
    final a = s.pick(4.0, 50.0, 78.0);
    final p = _windmill(a);
    final f = s.man(
      Pose(
        hips: p.hips - V(0, 0, s.pick(0, 8, 14)),
        up: p.up,
        front: p.front,
        twist: p.twist,
        right: s.pick(
          _racked.$1,
          const Arm.reach(V(10, 8, 34), elbow: V(0.6, 0, -1)),
          p.right,
        ),
        left: p.left,
        rightLeg: p.rightLeg,
        leftLeg: p.leftLeg,
      ),
    );
    s.kettlebell(
      f.rightFist,
      down: s.pick(_onArm, const V(0.6, -0.5, -0.6), const V(0.3, -0.75, -0.6)),
    );
  }),
  'kb-halo': Picture(Eye(25, 10), (s) {
    final at = s.pick(
      const V(0, 19, 52),
      const V(24, 0, 60),
      const V(0, -17, 54),
    );
    final f = s.man(_horns(_tall, at, elbow: const V(0.9, 0.3, -0.6)));
    s.kettlebell(f.mid, down: V.up);
  }),
  'kb-halo-overhead': Picture(Eye(55, 10), (s) {
    final at = s.pick(
      const V(0, 20, 26),
      const V(0, -17, 56),
      const V(0, 0, 100),
    );
    final f = s.man(
      _horns(
        _tall,
        at,
        elbow: s.pick(
          const V(0.8, 0.2, -1),
          const V(0.4, 0.6, 1),
          const V(0.4, 0.6, 1),
        ),
      ),
    );
    s.kettlebell(f.mid, down: s.pick(V.up, const V(0, -0.5, -1), V.up));
  }),
  'kb-triceps-extension': Picture(Eye(65, 9), (s) {
    final at = s.pick(
      const V(0, -19, 54),
      const V(0, -20, 80),
      const V(0, 2, 99),
    );
    final f = s.man(_horns(_tall, at, elbow: const V(0.4, 0.8, 1)));
    s.kettlebell(
      f.mid,
      down: s.pick(
        const V(0, -0.2, -1),
        const V(0, -1, -0.2),
        const V(0, -0.3, 1),
      ),
    );
  }),
  'kb-pirate-ships': Picture(Eye(14, 9), (s) {
    final x = s.pick(1.0, 0.0, -1.0);
    final at = s.pick(
      const V(44, 34, 150),
      const V(0, 16, 80),
      const V(-44, 34, 150),
    );
    final f = s.man(
      stand(
        Arm(at + const V(3, 0, 0), elbow: const V(1, -0.3, 0)),
        left: Arm(at - const V(3, 0, 0), elbow: const V(-1, -0.3, 0)),
        twist: 42 * x,
        feet: 26,
      ),
    );
    s.kettlebell(
      f.mid,
      down: s.pick(const V(0.6, 0.4, 0.7), _down, const V(-0.6, 0.4, 0.7)),
    );
  }),
  'kb-figure-8': Picture(Eye(22, 9), (s) {
    const low = Arm.chest(V(38, 22, 6), elbow: V(1, -0.4, 0)),
        through = Arm(V(-2, -12, 44), elbow: V(1, -0.2, 0));
    final right = s.pick(
      const Arm(V(4, 4, 42), elbow: V(1, -0.2, 0)),
      const Arm(V(46, 0, 46), elbow: V(1, -0.4, 0)),
      low,
    );
    final f = s.man(
      stand(
        s.pick(right, right, low),
        left: s.pick(low.mirrored, low.mirrored, through.mirrored),
        down: 28,
        back: 26,
        forward: 56,
        nod: -20,
        feet: 30,
        toes: 0.7,
      ),
    );
    s.kettlebell(s.pick(f.rightFist, f.rightFist, f.leftFist));
  }),
  'kb-between-legs': Picture(Eye(22, 9), (s) {
    const far = Arm.chest(V(38, 22, 6), elbow: V(1, -0.4, 0));
    final f = s.man(
      stand(
        s.pick(
          const Arm(V(40, 26, 44), elbow: V(1, -0.4, 0)),
          const Arm(V(3, -4, 42), elbow: V(1, -0.2, 0)),
          far,
        ),
        left: s.pick(
          far.mirrored,
          const Arm(V(-3, -4, 42), elbow: V(-1, -0.2, 0)),
          const Arm(V(-40, 26, 44), elbow: V(-1, -0.4, 0)),
        ),
        down: 26,
        back: 26,
        forward: 54,
        nod: -20,
        feet: 28,
        toes: 0.6,
      ),
    );
    s.kettlebell(s.pick(f.rightFist, f.mid, f.leftFist));
  }),
  'kb-lunge-pass': Picture(Eye(58, 9), (s) {
    const back = Leg(V(11, -48, 14), toes: V(0, 1, -0.7), knee: V(0, 1, -0.6)),
        front = Leg(V(-11, 36, ankleHeight), toes: V(0, 1, 0));
    final f = s.man(
      s.pick(
        stand(const Arm.reach(V(6, 4, -63), bar: V.front), left: idle),
        stand(
          const Arm(V(3, 20, 32), elbow: V(1, -0.4, 0)),
          left: const Arm(
            V(-34, 36, 60),
            elbow: V(-1, -0.4, 0),
            hand: Hand.relaxed,
          ),
          down: 38,
          forward: 30,
          nod: -10,
          rightLeg: back,
          leftLeg: front,
        ),
        stand(
          idle.mirrored,
          left: const Arm.reach(V(-10, 12, -60), bar: V.front),
          down: 34,
          forward: 6,
          rightLeg: back,
          leftLeg: front,
        ),
      ),
    );
    s.kettlebell(
      s.pick(f.rightFist, f.rightFist, f.leftFist),
      bar: s.pick(V.front, V.right, V.front),
    );
  }),
  'kb-push-up': Picture(Eye(40, 14), (s) {
    // The hand on the bell changes with each push.
    final low = s.t == 0.5;
    final onBell = Arm(
      V(s.pick(12, 24, 22), 50, s.pick(28, 28, 3)),
      elbow: const V(1, -0.8, 0),
      bar: V.front,
      hand: s.pick(Hand.fist, Hand.flat, Hand.flat),
      fingers: V.front,
    );
    s
      ..man(
        prone(
          s.pick(
            onBell,
            const Arm(
              V(30, 50, 3),
              elbow: V(1, -1, 0),
              hand: Hand.flat,
              fingers: V.front,
            ),
            const Arm(
              V(32, 50, 3),
              elbow: V(1, -0.6, 0),
              hand: Hand.flat,
              fingers: V.front,
            ),
          ),
          left: s.pick(
            const Arm(
              V(-32, 50, 3),
              elbow: V(-1, -0.6, 0),
              hand: Hand.flat,
              fingers: V.front,
            ),
            const Arm(V(-12, 50, 28), elbow: V(-1, -0.8, 0), bar: V.front),
            const Arm(V(-12, 50, 28), elbow: V(-1, -0.6, 0), bar: V.front),
          ),
          hips: V(0, 0, low ? 32 : 43),
          tilt: low ? 14 : 21,
        ),
      )
      ..kettlebell(V(s.pick(12, -12, -12), 50, 28), bar: V.front);
  }),
  'kb-floor-press': Picture(Eye(48, 20), (s) {
    final f = s.man(
      _onFloor(
        Arm.chest(
          V(s.pick(30, 26, 18), s.pick(20, 42, 63), 27),
          elbow: const V(1, -0.6, -0.4),
        ),
      ),
    );
    s.kettlebell(f.rightFist, down: const V(0.6, 0.45, -0.6));
  }),
  'kb-floor-press-leg-over': Picture(Eye(48, 20), (s) {
    final f = s.man(
      _onFloor(
        Arm.chest(
          V(s.pick(30, 26, 18), s.pick(20, 42, 63), 27),
          elbow: const V(1, -0.6, -0.4),
        ),
        legOver: true,
      ),
    );
    s.kettlebell(f.rightFist, down: const V(0.6, 0.45, -0.6));
  }),
  'kb-floor-press-alternating': Picture(Eye(48, 20), (s) {
    const low = Arm.chest(V(30, 20, 27), elbow: V(1, -0.6, -0.4)),
        high = Arm.chest(V(18, 63, 27), elbow: V(1, -0.6, -0.4));
    final f = s.man(
      supine(
        s.pick(high, low, low),
        left: s.pick(low, low, high).mirrored,
        rightLeg: planted(y: 46),
      ),
    );
    s
      ..kettlebell(f.rightFist, down: const V(0.6, 0.45, -0.6))
      ..kettlebell(f.leftFist, down: const V(-0.6, 0.45, -0.6));
  }),
  for (final lunge in [true, false])
    'kb-get-up-${lunge ? 'lunge' : 'squat'}': Picture(Eye(38, 12), (s) {
      const up = Arm.reach(V(0, 0, 65), elbow: V(1, 0, 0));
      final f = s.man(
        s.pick(
          _onFloor(up),
          lunge
              ? Pose(
                  hips: const V(0, -8, 52),
                  right: up,
                  left: _balance,
                  rightLeg: const Leg(
                    V(12, 34, ankleHeight),
                    toes: V(0.1, 1, 0),
                  ),
                  leftLeg: const Leg(
                    V(-10, -48, 8),
                    toes: V(0, 0.8, -0.9),
                    knee: V(0, 0.3, -1),
                  ),
                )
              : stand(
                  up,
                  left: _balance,
                  down: 52,
                  back: 20,
                  forward: 20,
                  nod: 0,
                  feet: 20,
                  toes: 0.6,
                ),
          stand(up, left: idle, feet: 14),
        ),
      );
      s.kettlebell(
        f.rightFist,
        down: s.t == 0 ? const V(0.6, 0.5, -0.5) : const V(0.5, -0.65, -0.55),
      );
    }),
  'kb-open-palm-clean': Picture(Eye(46, 10), (s) => _openPalm(s, two: true)),
  'kb-open-palm-clean-one': Picture(Eye(46, 10), _openPalm),
};

/// The bell flips at the top and lands in the palm, or in both palms.
void _openPalm(Stage s, {bool two = false}) {
  final x = two ? 0.0 : 16.0;
  final (grip, down) = s.pick(
    (V(two ? 0 : 5, 12, 29), -V.up),
    (V(x, 30, 100), const V(0, 0.5, -0.9)),
    // Upside down, the ball on the hand.
    (V(x, 36, 161), const V(0, -0.12, 1).unit * -1),
  );
  final palmed = s.t > 0.75;
  final ball = grip + down * 17.5;
  Arm arm(double side) => palmed
      ? Arm(
          ball + V(two ? 7 * side : 0, -7, -12),
          elbow: V(0.5 * side, -0.4, -1),
          hand: Hand.flat,
          fingers: V(two ? 0.5 * side : 0, 1, 0.35),
        )
      : Arm(
          grip + V(two ? 4 * side : 0, 0, 0),
          elbow: V(side, -0.3, s.t < 0.25 ? 0 : 0.4),
        );
  final body = s.pick<_Body>(_floor, _toes, _soft);
  s
    ..man(body(arm(1), two ? arm(-1) : (s.t < 0.25 ? _balance : idle)))
    ..kettlebell(grip, down: down);
}
