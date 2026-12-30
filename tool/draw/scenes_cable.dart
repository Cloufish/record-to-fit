import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'scenes_barbell.dart';
import 'solids.dart';
import 'stage.dart';

/// A short bar in both hands with the cable running from its middle.
void _shortBar(Stage s, Figure f, V to, {double half = 26}) {
  final d = (f.right.grip - f.left.grip).unit;
  s
    ..rod(f.mid - d * half, f.mid + d * half, 1.6)
    ..cable(f.mid, to);
}

/// Kneeling upright, or sitting back towards the heels by [back].
Pose kneel(
  Arm right, {
  Arm? left,
  double back = 0,
  double forward = 0,
  double bend = 0,
  double twist = 0,
  double nod = 0,
}) => Pose(
  hips: V(0, -back, 51 - back * 0.45),
  up: lean(forward),
  front: lean(forward + 90),
  bend: bend,
  twist: twist,
  nod: nod,
  right: right,
  left: left,
  rightLeg: const Leg(V(13, -42, 5), toes: V(0, -1, -0.05)),
);

final cablePictures = <String, Picture>{
  'cable-chest-press': Picture(Eye(38, 10), (s) {
    inclineFor(s, 86);
    final f = s.man(
      sit(
        Arm.chest(
          s.move(const V(27, 18, 25), const V(13, 62, 29)),
          elbow: const V(1, -0.6, -0.3),
        ),
        forward: -4,
      ),
    );
    s
      ..cable(f.right.grip, const V(62, -80, 84))
      ..cable(f.left.grip, const V(-62, -80, 84));
  }),
  'incline-cable-chest-press': Picture(Eye(45, 10), (s) {
    inclineFor(s, 45);
    final f = s.man(
      onIncline(
        Arm.chest(
          s.move(const V(27, 18, 25), const V(13, 62, 31)),
          elbow: const V(1, -0.6, -0.3),
        ),
        45,
      ),
    );
    s
      ..cable(f.right.grip, const V(60, -90, 6))
      ..cable(f.left.grip, const V(-60, -90, 6));
  }),
  'standing-cable-chest-press': Picture(Eye(38, 8), (s) {
    final f = s.man(
      stand(
        Arm.chest(
          s.move(const V(27, 16, 27), const V(13, 63, 30)),
          elbow: const V(1, -0.6, -0.2),
        ),
        down: 7,
        forward: 10,
        nod: -6,
        rightLeg: const Leg(V(12, 24, ankleHeight)),
        leftLeg: const Leg(V(-12, -32, 11), toes: V(-0.2, 1, -0.3)),
      ),
    );
    s
      ..cable(f.right.grip, const V(58, -90, 132))
      ..cable(f.left.grip, const V(-58, -90, 132));
  }),
  'cable-shoulder-press': Picture(Eye(28, 8), (s) {
    final f = s.man(
      stand(
        Arm.chest(
          s.pick(const V(29, 4, 38), const V(33, 2, 68), const V(22, 0, 101)),
          elbow: const V(1, 0.1, -1),
        ),
        feet: 16,
      ),
    );
    s
      ..cable(f.right.grip, const V(44, -26, 4))
      ..cable(f.left.grip, const V(-44, -26, 4));
  }),
  'seated-cable-shoulder-press': Picture(Eye(28, 9), (s) {
    inclineFor(s, 86);
    final f = s.man(
      sit(
        Arm.chest(
          s.pick(const V(29, 4, 38), const V(33, 2, 68), const V(22, 0, 101)),
          elbow: const V(1, 0.1, -1),
        ),
        forward: -4,
      ),
    );
    s
      ..cable(f.right.grip, const V(60, -22, 4))
      ..cable(f.left.grip, const V(-60, -22, 4));
  }),
  'cable-seated-lateral-raise': Picture(Eye(20, 12), (s) {
    s.bench(const V(0, 0, 45), along: V.right, length: 76);
    final d = V.up.turned(V.front, 180.0 - s.pick(14.0, 50.0, 88.0));
    final f = s.man(
      sit(
        Arm.chest(
          const V(19, 1, 33) + d * 62,
          bar: V.front,
          elbow: const V(0.2, -1, 0.3),
        ),
      ),
    );
    // The cables cross: each hand holds the one from the other side.
    s
      ..cable(f.right.grip, const V(-70, 6, 12))
      ..cable(f.left.grip, const V(70, 6, 12));
  }),
  'elevated-cable-row': Picture(Eye(68, 12), (s) {
    s
      ..box(const V(0, 0, 24), const V(38, 56, 8), edge: 2)
      ..box(const V(0, 0, 10), const V(30, 46, 20))
      ..box(const V(0, 80, 26), const V(50, 6, 32), ay: const V(0, 1, 0.35));
    final f = s.man(
      Pose(
        hips: const V(0, 0, 38),
        up: lean(s.pick(18, 4, -8)),
        front: lean(s.pick(108, 94, 82)),
        right: Arm(
          V(6, s.pick(72, 46, 20), s.pick(80, 76, 72)),
          elbow: const V(0.5, -1, -0.5),
          bar: V.up,
        ),
        rightLeg: const Leg(
          V(12, 70, 26),
          toes: V(0.1, 0.35, 1),
          knee: V(0.1, 0, 1),
        ),
      ),
    );
    s.cable(f.mid, const V(0, 175, 92));
  }),
  'one-arm-lat-pulldown': Picture(Eye(215, 10), (s) {
    s
      ..box(const V(0, 0, 41), const V(34, 34, 8), edge: 2)
      ..post(const V(0, 0, 3), const V(0, 0, 37))
      ..post(const V(0, -20, 3), const V(0, 52, 3))
      ..post(const V(0, 46, 3), const V(0, 46, 60))
      ..rod(const V(-24, 40, 68), const V(24, 40, 68), 5);
    final f = s.man(
      sit(
        Arm(
          s.pick(
            const V(17, 16, 168),
            const V(27, 14, 138),
            const V(25, 8, 108),
          ),
          elbow: const V(1, 0.1, -1),
        ),
        left: const Arm(
          V(-20, 26, 72),
          elbow: V(-1, -0.6, 0),
          hand: Hand.flat,
          fingers: V(0.2, 1, -0.2),
        ),
        forward: s.pick(4, 0, -8),
      ),
    );
    s.cable(f.right.grip, const V(8, 26, 218));
  }),
  'kneeling-high-row': Picture(Eye(75, 8), (s) {
    final pulley = s.tower(const V(0, 150, 0), const V(0, -1, 0));
    final f = s.man(
      kneel(
        Arm(
          s.pick(
            const V(8, 72, 132),
            const V(12, 50, 118),
            const V(12, 24, 104),
          ),
          elbow: const V(0.7, -1, -0.5),
          bar: V.up,
        ),
        forward: s.pick(12, 5, -4),
      ),
    );
    s
      ..cable(f.right.grip, pulley)
      ..cable(f.left.grip, pulley);
  }),
  'kneeling-one-arm-row': Picture(Eye(75, 8), (s) {
    final pulley = s.tower(const V(0, 150, 0), const V(0, -1, 0));
    final f = s.man(
      kneel(
        Arm(
          s.pick(
            const V(12, 74, 134),
            const V(17, 50, 118),
            const V(20, 20, 102),
          ),
          elbow: const V(0.7, -1, -0.5),
          bar: V.up,
        ),
        left: const Arm(
          V(-22, 6, 62),
          elbow: V(-1, -0.6, 0),
          hand: Hand.relaxed,
        ),
        forward: s.pick(12, 5, -4),
        twist: s.pick(-10, 0, 10),
      ),
    );
    s.cable(f.right.grip, pulley);
  }),
  'rope-straight-arm-pulldown': Picture(Eye(72, 8), (s) {
    final pulley = s.tower(const V(0, 118, 0), const V(0, -1, 0));
    final a = s.pick(22.0, -24.0, -72.0) * pi / 180;
    final f = s.man(
      stand(
        Arm.chest(
          V(8, -1 + 62 * cos(a), 33.5 + 62 * sin(a)),
          elbow: const V(1, -0.2, -0.3),
          bar: V.up,
        ),
        forward: 16,
        back: 12,
        down: 5,
        nod: -8,
      ),
    );
    s
      ..cable(f.right.grip, pulley)
      ..cable(f.left.grip, pulley);
  }),
  'reverse-cable-curl': Picture(Eye(52, 8), (s) {
    final a = s.pick(-84.0, -8.0, 52.0) * pi / 180;
    final f = s.man(
      stand(
        Arm.chest(
          V(19, 1 + 35 * cos(a), 3 + 35 * sin(a)),
          elbow: const V(0.2, -0.6, -1),
        ),
      ),
    );
    _shortBar(s, f, const V(0, 78, 4));
  }),
  'one-arm-crossover': Picture(Eye(24, 8), (s) {
    final pulley = s.tower(
      const V(112, -14, 0),
      const V(-1, 0.1, 0),
      pulley: 176,
    );
    final f = s.man(
      stand(
        Arm.chest(
          s.pick(const V(72, 16, 44), const V(52, 46, 26), const V(2, 56, 8)),
          elbow: const V(0.6, -1, 0.2),
          bar: V.up,
        ),
        left: const Arm(
          V(-20, 6, 98),
          elbow: V(-1, -0.4, 0),
          hand: Hand.flat,
          fingers: V(1, 0.3, -0.4),
        ),
        forward: 8,
        down: 5,
        rightLeg: const Leg(V(13, -18, ankleHeight)),
        leftLeg: const Leg(V(-13, 22, ankleHeight)),
      ),
    );
    s.cable(f.right.grip, pulley);
  }),
  'low-crossover': Picture(Eye(12, 8), (s) {
    final r = s.tower(const V(108, -14, 0), const V(-1, 0.1, 0), pulley: 14);
    final l = s.tower(const V(-108, -14, 0), const V(1, 0.1, 0), pulley: 14);
    final f = s.man(
      stand(
        Arm.chest(
          s.pick(const V(46, 8, -14), const V(38, 40, 8), const V(7, 56, 34)),
          elbow: const V(0.7, -1, -0.2),
          bar: V.front,
        ),
        down: 5,
        forward: 5,
        rightLeg: const Leg(V(13, 18, ankleHeight)),
        leftLeg: const Leg(V(-13, -18, ankleHeight)),
      ),
    );
    s
      ..cable(f.right.grip, r)
      ..cable(f.left.grip, l);
  }),
  'cable-iron-cross': Picture(Eye(8, 8), (s) {
    final r = s.tower(const V(112, 0, 0), const V(-1, 0, 0), pulley: 186);
    final l = s.tower(const V(-112, 0, 0), const V(1, 0, 0), pulley: 186);
    final d = V.up.turned(V.front, 180.0 - s.pick(96.0, 60.0, 24.0));
    final f = s.man(
      stand(
        Arm.chest(
          const V(19, 1, 33) + d * 63,
          bar: V.front,
          elbow: const V(0.2, -1, 0.2),
        ),
        feet: 17,
      ),
    );
    s
      ..cable(f.right.grip, r)
      ..cable(f.left.grip, l);
  }),
  'kneeling-cable-crunch': Picture(Eye(68, 8), (s) {
    final pulley = s.tower(const V(0, 84, 0), const V(0, -1, 0));
    final f = s.man(
      kneel(
        const Arm.chest(V(9, 8, 55), elbow: V(0.6, 0.9, -0.6), bar: V.up),
        back: 13,
        forward: s.pick(10, 28, 46),
        bend: s.pick(2, 22, 44),
        nod: s.pick(4, 14, 22),
      ),
    );
    s
      ..cable(f.right.grip, pulley)
      ..cable(f.left.grip, pulley);
  }),
  'kneeling-cable-crunch-twist': Picture(Eye(40, 10), (s) {
    // Up, then an elbow to the opposite knee.
    final pulley = s.tower(const V(0, 84, 0), const V(0, -1, 0));
    final f = s.man(
      kneel(
        const Arm.chest(V(9, 8, 55), elbow: V(0.6, 0.9, -0.6), bar: V.up),
        back: 13,
        forward: s.pick(10, 36, 36),
        bend: s.pick(2, 34, 34),
        nod: s.pick(4, 16, 16),
        twist: s.pick(0, 32, -32),
      ),
    );
    s
      ..cable(f.right.grip, pulley)
      ..cable(f.left.grip, pulley);
  }),
  'standing-rope-crunch': Picture(Eye(62, 8), (s) {
    final pulley = s.tower(const V(0, -58, 0), V.front);
    final f = s.man(
      stand(
        const Arm.chest(V(9, 10, 43), elbow: V(0.6, 0.9, -0.8), bar: V.up),
        forward: s.pick(4, 18, 34),
        bend: s.pick(0, 18, 36),
        nod: s.pick(0, 8, 16),
        back: s.pick(0, 5, 10),
        down: 5,
      ),
    );
    s
      ..cable(f.right.grip, pulley)
      ..cable(f.left.grip, pulley);
  }),
  'cable-reverse-crunch': Picture(Eye(70, 12), (s) {
    final pulley = s.tower(
      const V(0, 150, 0),
      const V(0, -1, 0),
      pulley: 14,
      height: 150,
    );
    final lift = s.pick(0.0, 5.0, 11.0);
    final ankle = s.pick(
      const V(9, 74, 40),
      const V(9, 44, 62),
      const V(9, 2, 72),
    );
    s.man(
      supine(
        const Arm(
          V(30, -28, 4),
          elbow: V(1, -0.6, 0),
          hand: Hand.flat,
          fingers: V(0.2, 1, 0),
        ),
        hips: lift,
        raise: -lift * 1.2,
        rightLeg: Leg(
          ankle,
          toes: const V(0, 0.4, 1),
          knee: const V(0, -0.3, 1),
        ),
      ),
    );
    s
      ..cable(ankle + const V(0, 4, 2), pulley)
      ..cable(ankle.mirrored + const V(0, 4, 2), pulley);
  }),
  'cable-russian-twist': Picture(Eye(48, 22), (s) {
    s.ball(const V(0, -26, 27), 27);
    final a = s.pick(62.0, 0.0, -62.0);
    final d = V.up.turned(V.front, a);
    final hands = const V(0, -40, 60) + d * 47;
    final f = s.man(
      Pose(
        hips: const V(0, 12, 46),
        up: const V(0, -1, 0.12),
        front: const V(0, 0.12, 1),
        twist: -a * 0.45,
        nod: 8,
        right: Arm(
          hands + const V(3, 0, 0),
          elbow: const V(1, 0, -0.4),
          bar: V.front,
        ),
        left: Arm(
          hands - const V(3, 0, 0),
          elbow: const V(-1, 0, -0.4),
          bar: V.front,
        ),
        rightLeg: const Leg(V(20, 52, ankleHeight), knee: V(0.2, 0.4, 1)),
      ),
    );
    s.cable(f.mid, const V(150, -44, 66));
  }),
  'cable-lift': Picture(Eye(20, 8), (s) {
    final pulley = s.tower(const V(108, 10, 0), const V(-1, 0, 0), pulley: 16);
    final hands = s.pick(
      const V(36, 24, 72),
      const V(6, 60, 108),
      const V(-44, 34, 164),
    );
    final f = s.man(
      stand(
        Arm(hands + const V(3, 0, -3), elbow: const V(1, 0, -0.6), bar: V.up),
        left: Arm(
          hands + const V(-3, 0, 3),
          elbow: const V(-1, 0, -0.6),
          bar: V.up,
        ),
        twist: s.pick(38, 0, -32),
        forward: s.pick(16, 5, 0),
        down: s.pick(17, 8, 2),
        feet: 24,
      ),
    );
    s.cable(f.mid, pulley);
  }),
  'cable-external-rotation': Picture(Eye(14, 12), (s) {
    final pulley = s.tower(const V(-108, 14, 0), const V(1, 0, 0), pulley: 112);
    final a = s.pick(-62.0, 0.0, 62.0) * pi / 180;
    final f = s.man(
      stand(
        Arm.chest(
          V(22 + 34 * sin(a), 2 + 34 * cos(a), 5),
          elbow: const V(0.3, -0.5, -1),
          bar: V.up,
        ),
        left: const Arm.chest(
          V(-22, 6, -8),
          elbow: V(-1, -0.4, 0),
          hand: Hand.flat,
          fingers: V(1, 0.3, -0.4),
        ),
      ),
    );
    s.cable(f.right.grip, pulley);
  }),
  'cable-deadlift': Picture(Eye(48, 9), (s) {
    s.box(const V(0, 6, 4), const V(70, 46, 8));
    final p = s.pick(
      stand(
        const Arm(V(25, 12, 34), elbow: V(1, -0.2, 0)),
        down: 46,
        back: 26,
        forward: 48,
        nod: -22,
        floor: 8,
      ),
      stand(
        const Arm(V(25, 12, 60), elbow: V(1, -0.2, 0)),
        down: 14,
        back: 24,
        forward: 42,
        nod: -16,
        floor: 8,
      ),
      stand(const Arm(V(25, 11, 86), elbow: V(1, -0.2, 0)), floor: 8),
    );
    final f = s.man(p);
    s
      ..cable(f.right.grip, const V(28, 12, 6))
      ..cable(f.left.grip, const V(-28, 12, 6));
  }),
};
