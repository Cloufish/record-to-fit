import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'scenes_abs.dart' show beside, crossed;
import 'scenes_barbell.dart' show benchTop, inclineFor, onBench, onIncline;
import 'scenes_dumbbell.dart' show forwards, idle, onHip, sideways;
import 'solids.dart';
import 'stage.dart';

const _barOnBack = Arm.chest(V(32, -11, 35.5), elbow: V(0.3, -0.5, -1));

/// A pole to tie a band to.
void _pole(Stage s, V foot, {double height = 150}) {
  s
    ..post(foot, foot + V.up * height, 6)
    ..post(foot + const V(-22, 0, 3), foot + const V(22, 0, 3))
    ..post(foot + const V(0, -22, 3), foot + const V(0, 22, 3));
}

/// Both ends of a band under the feet.
void _bandUnderFeet(Stage s, Figure f, {double x = 11, double y = 6}) => s
  ..band([f.rightFist, V(x, y, 2)])
  ..band([f.leftFist, V(-x, y, 2)]);

Pose _hinge(Arm arm, double a, {double floor = 0, double back = 0.5}) => stand(
  arm,
  down: a * 0.12,
  back: a * back * 0.7,
  forward: a,
  nod: -a * 0.25,
  floor: floor,
);

/// The uprights of a rack with pins at height [z].
void _rack(Stage s, double z, {double y = 0}) {
  for (final m in [1.0, -1.0]) {
    s
      ..post(V(52 * m, y - 12, 0), V(52 * m, y - 12, 190), 6)
      ..post(V(52 * m, y - 34, 3), V(52 * m, y + 26, 3), 6)
      ..post(V(52 * m, y - 12, z), V(52 * m, y + 26, z), 4);
  }
  s.post(V(-55, y - 12, 190), V(55, y - 12, 190), 6);
}

/// A boxes under each end of a barbell, [z] high.
void _blocks(Stage s, double z, {double y = 14}) {
  for (final m in [1.0, -1.0]) {
    s.box(V(66 * m, y, z / 2), V(24, 44, z));
  }
}

/// A lever of a plate machine from its pivot to the hand, with a plate on it.
void _lever(
  Stage s,
  V pivot,
  V hand, {
  double plateAt = 0.35,
  V axis = V.right,
}) {
  final d = (hand - pivot).unit;
  s
    ..post(pivot, hand - d * 1, 4)
    ..disc(pivot.lerp(hand, plateAt) + axis * (7 * pivot.x.sign), axis, r: 15)
    ..rod(hand - axis * 6, hand + axis * 6, 1.7);
}

void _sitMachine(Stage s, {double back = 80}) =>
    s.incline(const V(0, -11, 45), back);

final machinePictures = <String, Picture>{
  // ---- Machines
  'reverse-hyperextension': Picture(Eye(66, 10), (s) {
    s
      ..pad(const V(0, -4, 96), const V(0, 84, 96), V.up, width: 40, thick: 10)
      ..post(const V(0, 66, 0), const V(0, 66, 86), 8)
      ..post(const V(0, 10, 0), const V(0, 10, 86), 8)
      ..post(const V(0, 0, 4), const V(0, 78, 4), 7)
      ..post(const V(-26, 72, 3), const V(26, 72, 3), 6)
      ..post(const V(-26, 6, 3), const V(26, 6, 3), 6)
      ..rod(const V(-28, 62, 80), const V(28, 62, 80), 1.8);
    s.man(
      Pose(
        hips: const V(0, -8, 107),
        up: V.front,
        front: -V.up,
        nod: -8,
        right: const Arm(V(25, 62, 80), elbow: V(1, 0.3, 0)),
        rightLeg: s.pick(
          const Leg(V(8, 18, 26), knee: V(0, 1, -0.2), toes: V(0, 1, -0.2)),
          const Leg(V(8, -64, 41), knee: V(0, 1, -1), toes: V(0, 0, -1)),
          const Leg(V(8, -94, 106), knee: V(0, 0, -1), toes: V(0, -0.8, -0.6)),
        ),
      ),
    );
  }),
  'glute-ham-raise': Picture(Eye(66, 10), (s) {
    s
      ..solids.add(Rod(700, const V(-26, 4, 60), const V(26, 4, 60), 12))
      ..box(const V(0, -58, 78), const V(44, 5, 34))
      ..rod(const V(-20, -42, 89), const V(20, -42, 89), 4.5)
      ..post(const V(0, 4, 0), const V(0, 4, 48), 8)
      ..post(const V(0, -58, 0), const V(0, -58, 62), 8)
      ..post(const V(0, -76, 4), const V(0, 40, 4), 7)
      ..post(const V(-26, 34, 3), const V(26, 34, 3), 6)
      ..post(const V(-26, -70, 3), const V(26, -70, 3), 6);
    final a = s.pick(92.0, 52.0, 10.0);
    s.man(
      Pose(
        hips: const V(0, 0, 78) + lean(a) * 43.5,
        up: lean(a),
        front: lean(a + 90),
        right: crossed,
        nod: -6,
        rightLeg: const Leg(
          V(9, -43, 79),
          knee: V(0, 1, -0.7),
          toes: V(0, -0.2, -1),
        ),
      ),
    );
  }),
  'machine-calf-press': Picture(Eye(64, 10), (s) {
    _sitMachine(s, back: 62);
    final y = s.pick(88.0, 91.0, 96.0);
    s
      ..box(V(0, y + 3, 82), const V(52, 6, 44))
      ..post(V(0, y + 6, 72), V(0, 150, 72), 7)
      ..box(const V(0, 156, 62), const V(30, 22, 124))
      ..man(
        Pose(
          hips: const V(0, 0, 55),
          up: lean(-28),
          front: lean(62),
          right: const Arm(V(23, 6, 50), elbow: V(1, -0.6, 0), bar: V.front),
          rightLeg: Leg(
            const V(9, 78, 66),
            knee: V.up,
            toes: s.pick(
              const V(0, -0.2, 1),
              const V(0, 0.1, 1),
              const V(0, 0.55, 1),
            ),
          ),
        ),
      );
  }),
  'machine-ab-crunch': Picture(Eye(62, 10), (s) {
    s
      ..box(const V(0, -2, 41), const V(38, 38, 8), edge: 2)
      ..post(const V(0, -4, 0), const V(0, -4, 37), 7)
      ..post(const V(0, -34, 0), const V(0, -34, 150), 8)
      ..post(const V(0, -40, 4), const V(0, 44, 4), 7)
      ..post(const V(-24, -38, 3), const V(24, -38, 3), 6)
      ..box(const V(0, -26, 92), const V(34, 8, 34), edge: 2);
    final a = s.pick(-2.0, 14.0, 30.0);
    final ankle = s.pick(
      const V(11, 36, 24),
      const V(11, 40, 34),
      const V(11, 42, 45),
    );
    final f = s.man(
      Pose(
        hips: const V(0, 0, 55),
        up: lean(a),
        front: lean(a + 90),
        bend: s.pick(0, 18, 34),
        nod: 6,
        right: const Arm.chest(
          V(15, 13, 52),
          elbow: V(0.3, 1, -0.4),
          bar: V.right,
        ),
        rightLeg: Leg(ankle, knee: const V(0.1, 0.6, 1)),
      ),
    );
    final knee = V(0, 34, 50);
    s
      ..rod(ankle.mirrored + const V(-8, 6, 4), ankle + const V(8, 6, 4), 4.5)
      ..post(knee, V(0, ankle.y + 6, ankle.z + 4), 4);
    for (final h in [f.rightFist, f.leftFist]) {
      final x = 24.0 * h.x.sign;
      s
        ..rod(h - V.right * 5, h + V.right * 5, 1.7)
        ..post(V(x, -34, 136), V(x, h.y, h.z), 4);
    }
    s.post(const V(-26, -34, 136), const V(26, -34, 136), 5);
  }),
  'machine-incline-press': Picture(Eye(42, 10), (s) {
    _sitMachine(s, back: 68);
    final f = s.man(
      onIncline(
        Arm.chest(
          s.pick(const V(28, 18, 30), const V(25, 40, 38), const V(21, 60, 46)),
          elbow: const V(1, -0.6, -0.4),
        ),
        68,
      ),
    );
    for (final h in [f.rightFist, f.leftFist]) {
      _lever(s, V(42 * h.x.sign, -52, 164), h, plateAt: 0.18);
    }
    s
      ..post(const V(-44, -52, 164), const V(44, -52, 164), 6)
      ..post(const V(0, -56, 0), const V(0, -56, 164), 7);
  }),
  'machine-high-row': Picture(Eye(48, 10), (s) {
    s
      ..box(const V(0, 0, 41), const V(34, 34, 8), edge: 2)
      ..post(const V(0, 0, 0), const V(0, 0, 37))
      ..post(const V(0, -16, 3), const V(0, 96, 3))
      ..post(const V(-24, 90, 3), const V(24, 90, 3))
      ..post(const V(0, 90, 0), const V(0, 90, 190), 7)
      ..box(const V(0, 28, 104), const V(26, 7, 34), edge: 2)
      ..post(const V(0, 30, 104), const V(0, 90, 104));
    final f = s.man(
      sit(
        Arm(
          s.pick(
            const V(22, 40, 152),
            const V(27, 24, 132),
            const V(27, 8, 112),
          ),
          elbow: const V(0.8, -0.8, -0.8),
        ),
        forward: s.pick(8, 3, -2),
      ),
    );
    for (final h in [f.rightFist, f.leftFist]) {
      _lever(s, V(34 * h.x.sign, 90, 186), h, plateAt: 0.22);
    }
    s.post(const V(-38, 90, 186), const V(38, 90, 186), 6);
  }),
  'frame-shrug': Picture(Eye(38, 10), (s) {
    final up = s.pick(0.0, 3.0, 6.0);
    final f = s.man(
      stand(
        const Arm.reach(V(12, 4, -61), elbow: V(1, -0.6, 0), bar: V.front),
        shrug: up,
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
  'calf-machine-shrug': Picture(Eye(44, 9), (s) {
    final up = s.pick(0.0, 3.0, 6.0);
    s
      ..post(const V(0, -50, 0), const V(0, -50, 196), 9)
      ..post(const V(0, -62, 3), const V(0, 26, 3), 7)
      ..post(const V(-28, -54, 3), const V(28, -54, 3), 6)
      ..man(
        stand(
          const Arm.chest(
            V(26, 3, -27),
            elbow: V(1, -0.6, 0),
            hand: Hand.relaxed,
          ),
          shrug: up,
        ),
      );
    for (final m in [1.0, -1.0]) {
      s
        ..box(V(17 * m, 0, 154 + up), const V(13, 26, 8), edge: 2)
        ..post(V(17 * m, -8, 160 + up), V(17 * m, -46, 168 + up), 5);
    }
    s.post(V(-20, -46, 168 + up), V(20, -46, 168 + up), 6);
  }),
  'one-leg-extension': Picture(Eye(62, 10), (s) {
    _sitMachine(s, back: 78);
    final a = s.pick(-84.0, -40.0, 2.0) * pi / 180;
    final knee = const V(10, 44, 56);
    final ankle = knee + V(0, cos(a), sin(a)) * 42.5;
    s
      ..man(
        Pose(
          hips: const V(0, 0, 55),
          up: lean(-10),
          front: lean(80),
          right: const Arm(V(23, 2, 50), elbow: V(1, -0.6, 0), bar: V.front),
          rightLeg: Leg(
            ankle,
            knee: V.up,
            toes: V(0, cos(a) * 0.4 - sin(a), 1 + sin(a) * 0.9),
          ),
          leftLeg: const Leg(V(-10, 46, 13), knee: V(0, 0.4, 1)),
        ),
      )
      ..rod(
        ankle + V(-9, -sin(a) * 8 - cos(a) * 6, cos(a) * 8 - sin(a) * 6),
        ankle + V(9, -sin(a) * 8 - cos(a) * 6, cos(a) * 8 - sin(a) * 6),
        4.5,
      )
      ..post(
        knee + const V(13, 0, -2),
        ankle + V(13, -cos(a) * 6, -sin(a) * 6),
        4,
      )
      ..disc(knee + const V(16, 0, -2), V.right, r: 9);
  }),

  // ---- Smith machine
  'smith-hip-raise': Picture(Eye(58, 12), (s) {
    s.bench(const V(0, -46, 45), length: 120);
    final up = s.pick(0.0, 6.0, 13.0);
    s
      ..man(
        supine(
          const Arm(V(22, -34, 40), elbow: V(1, -0.6, -0.4), bar: V.front),
          on: 45,
          hips: up,
          raise: -up * 1.1,
          bend: up * 0.8,
          rightLeg: Leg(
            V(9, 2, 140 + up),
            toes: const V(0, 1, 0.1),
            knee: const V(0, -1, 0),
          ),
        ),
      )
      ..smith(V(0, 6, 150 + up), height: 200);
  }),
  'smith-leg-press': Picture(Eye(58, 12), (s) {
    final z = s.pick(66.0, 86.0, 104.0);
    s
      ..man(
        supine(
          beside,
          rightLeg: Leg(
            V(11, 6, z - 10),
            toes: const V(0, 1, 0.1),
            knee: const V(0.2, -1, 0.3),
          ),
        ),
      )
      ..smith(V(0, 10, z), height: 170);
  }),
  'smith-one-arm-row': Picture(Eye(30, 9), (s) {
    final z = s.pick(80.0, 100.0, 122.0);
    s
      ..man(stand(Arm(V(28, 13, z), elbow: const V(1, -0.1, 0.9)), left: idle))
      ..smith(V(0, 13, z));
  }),
  'smith-pistol-squat': Picture(Eye(56, 9), (s) {
    final d = s.pick(2.0, 24.0, 48.0);
    final f = s.man(
      stand(
        _barOnBack,
        down: d,
        back: d * 0.42,
        forward: d * 0.36,
        nod: -d * 0.2,
        rightLeg: const Leg(V(6, 6, ankleHeight), toes: V(0.1, 1, 0)),
        leftLeg: s.pick(
          const Leg(V(-10, 34, 20), toes: V(0, 1, 0.4)),
          const Leg(V(-9, 66, 32), toes: V(0, 0.6, 1), knee: V(0, 0.3, 1)),
          const Leg(V(-9, 62, 36), toes: V(0, 0.3, 1), knee: V.up),
        ),
      ),
    );
    s.smith(f.mid);
  }),
  'smith-lunge': Picture(Eye(58, 9), (s) {
    const front = Leg(V(10, 34, ankleHeight)),
        back = Leg(V(10, -44, 14), toes: V(0, 1, -0.7), knee: V(0, 1, -0.6));
    final x = s.pick(1.0, 0.0, -1.0);
    final f = s.man(
      x == 0
          ? stand(
              _barOnBack,
              down: -4,
              rightLeg: const Leg(V(10, 8, 22), toes: V(0, 1, -0.6)),
              leftLeg: const Leg(V(-10, -10, 22), toes: V(0, 1, -0.6)),
            )
          : stand(
              _barOnBack,
              down: 36,
              forward: 4,
              rightLeg: x > 0 ? front : back,
              leftLeg: (x > 0 ? back : front).mirrored,
            ),
    );
    s.smith(f.mid);
  }),
  'smith-clean': Picture(Eye(35, 9), (s) {
    final f = s.man(
      s.pick(
        stand(
          const Arm(V(30, 13, 60), elbow: V(1, -0.2, 0)),
          down: 12,
          back: 22,
          forward: 38,
          nod: -18,
        ),
        stand(
          const Arm(V(30, 13, 112), elbow: V(1, -0.1, 0.9)),
          back: 2,
          forward: 3,
          heels: 7,
        ),
        stand(
          const Arm.chest(V(20, 12.5, 37), elbow: V(0.25, 1, 0.45)),
          down: 14,
          back: 7,
          forward: 8,
          feet: 16,
        ),
      ),
    );
    s.smith(f.mid);
  }),
  for (final smith in [true, false])
    '${smith ? 'smith' : 'barbell'}-incline-shoulder-raise': Picture(
      Eye(42, 10),
      (s) {
        inclineFor(s, 48);
        final up = s.pick(0.0, 6.0, 12.0);
        final f = s.man(
          sit(
            Arm.reach(
              V(9, 30, 55.5).unit * 64.0 + V(0, up * 0.25, up * 0.5),
              elbow: const V(1, 0, -0.5),
            ),
            forward: -42,
            bend: up,
          ),
        );
        if (smith) {
          s.smith(f.mid, height: 200);
        } else {
          s.barbell(f.mid);
        }
      },
    ),

  // ---- Barbell, one for each way to hold it
  'anti-gravity-press': Picture(Eye(62, 10), (s) {
    s.barbell(
      s
          .man(
            chestDown(
              s,
              42,
              s.pick(
                const Arm.reach(V(6, 24, -8), elbow: V(0.5, 0.2, -1)),
                const Arm.reach(V(6, 46, -2), elbow: V(0.6, 0, -1)),
                const Arm.reach(V(3, 64, 4), elbow: V(1, 0, -0.6)),
              ),
              nod: -8,
            ),
          )
          .mid,
      half: 60,
      plate: 12,
    );
  }),
  'incline-straight-raise': Picture(Eye(62, 10), (s) {
    s.barbell(
      s
          .man(
            chestDown(
              s,
              42,
              Arm.reach(
                forwards(s.pick(6, 48, 92), 0.05) * 63,
                elbow: const V(1, -0.2, 0),
              ),
              nod: -4,
            ),
          )
          .mid,
      half: 60,
      plate: 12,
    );
  }),
  'incline-bench-pull': Picture(Eye(40, 12), (s) {
    s.dumbbells(
      s.man(
        chestDown(
          s,
          34,
          s.pick(
            const Arm.reach(V(2, 3, -64)),
            const Arm.reach(V(22, 2, -40), elbow: V(1, -0.2, 0)),
            const Arm.reach(V(30, 0, -26), elbow: V(1, -0.2, 0)),
          ),
        ),
      ),
    );
  }),
  'plate-steering': Picture(Eye(20, 9), (s) {
    final a = s.pick(-62.0, 0.0, 62.0) * pi / 180;
    final d = V(cos(a), 0, sin(a));
    final p = stand(idle);
    final at = const V(0, 60, 0) + V(0, 0, p.hips.z + 47);
    s
      ..man(
        stand(
          Arm(
            at + d * 15,
            elbow: const V(1, -0.2, -0.6),
            bar: d.cross(V.front),
          ),
          left: Arm(
            at - d * 15,
            elbow: const V(-1, -0.2, -0.6),
            bar: d.cross(V.front),
          ),
          feet: 14,
        ),
      )
      ..disc(at, V.front, r: 15);
  }),
  'no-hands-front-squat': Picture(Eye(52, 9), (s) {
    final d = s.pick(1.0, 24.0, 48.0);
    final f = s.man(
      stand(
        Arm.reach(
          const V(-2, 62, 6),
          elbow: const V(1, -0.2, -0.3),
          hand: Hand.relaxed,
        ),
        down: d,
        back: d * 0.44,
        forward: d * 0.4,
        nod: -d * 0.24,
        feet: 17,
        toes: 0.5,
      ),
    );
    s.barbell(f.chest(0, 14, 34));
  }),
  'good-morning-pins': Picture(Eye(56, 10), (s) {
    _rack(s, 94, y: 44);
    s.barbell(s.man(_hinge(_barOnBack, s.pick(74, 42, 4))).mid);
  }),
  'good-morning-straps': Picture(Eye(56, 10), (s) {
    final f = s.man(_hinge(_barOnBack, s.pick(74, 42, 4)));
    s.barbell(f.mid);
    for (final m in [1.0, -1.0]) {
      final at = f.mid + V.right * (46 * m);
      s
        ..solids.add(Ring(700 + (m > 0 ? 0 : 1), at, V.right, 5, 1.2))
        ..band([
          at + V.up * 5,
          s.pick(
                const V(0, 16, 236),
                const V(0, 16, 236),
                const V(0, 16, 236),
              ) +
              V.right * (46 * m),
        ]);
    }
  }),
  'kneeling-jump-squat': Picture(Eye(58, 9), (s) {
    final f = s.man(
      s.pick(
        Pose(
          hips: const V(0, -30, 24),
          up: lean(20),
          front: lean(110),
          right: _barOnBack,
          nod: -8,
          rightLeg: const Leg(
            V(14, -42, 5),
            toes: V(0, -1, -0.05),
            knee: V(0, 1, 0),
          ),
        ),
        Pose(
          hips: const V(0, 0, 72),
          up: lean(8),
          front: lean(98),
          right: _barOnBack,
          rightLeg: const Leg(
            V(14, -30, 22),
            toes: V(0, 0.4, -1),
            knee: V(0.1, 1, 0),
          ),
        ),
        stand(
          _barOnBack,
          down: 46,
          back: 22,
          forward: 24,
          nod: -12,
          feet: 17,
          toes: 0.5,
        ),
      ),
    );
    s.barbell(f.mid, plate: 14);
  }),
  'landmine-press-squat': Picture(Eye(52, 10), (s) {
    final f = s.man(
      s.pick(
        stand(
          const Arm.chest(V(11, 24, 27), elbow: V(0.8, -0.2, -1), bar: V.up),
          down: 36,
          back: 20,
          forward: 26,
          nod: -10,
          feet: 19,
          toes: 0.5,
        ),
        stand(
          const Arm.chest(V(11, 24, 30), elbow: V(0.8, -0.2, -1), bar: V.up),
          down: 3,
          forward: 6,
          feet: 19,
        ),
        stand(
          const Arm.chest(V(11, 50, 62), elbow: V(0.8, -0.2, -1), bar: V.up),
          forward: 10,
          heels: 5,
          feet: 19,
        ),
      ),
    );
    const base = V(0, 168, 3);
    final d = (f.mid - base).unit;
    s
      ..rod(base, f.mid + d * 4, 1.8)
      ..rod(f.leftFist - V.right * 3, f.rightFist + V.right * 3, 1.8)
      ..disc(f.mid - d * 16, d)
      ..box(base, const V(22, 22, 6));
  }),
  'rack-delivery': Picture(Eye(35, 9), (s) {
    s.barbell(
      s
          .man(
            stand(
              s.pick(
                const Arm.chest(V(38, 12, 4), elbow: V(1, 0, 1)),
                const Arm.chest(V(30, 22, 22), elbow: V(1, -0.2, -0.2)),
                const Arm.chest(V(20, 12.5, 37), elbow: V(0.25, 1, 0.45)),
              ),
              down: 3,
            ),
          )
          .mid,
      plate: 0,
    );
  }),
  'deficit-rdl': Picture(Eye(50, 9), (s) {
    s.box(const V(0, 2, 5), const V(58, 40, 10));
    s.barbell(
      s
          .man(
            _hinge(
              Arm.reach(V(6, s.pick(6, 2, 0), -64), elbow: const V(1, -0.2, 0)),
              s.pick(2, 40, 74),
              floor: 10,
            ),
          )
          .mid,
    );
  }),
  'bench-bent-over-row': Picture(Eye(54, 10), (s) {
    s
      ..bench(const V(0, 4, 30), length: 116, width: 30)
      ..barbell(
        s
            .man(
              stand(
                s.pick(
                  const Arm.reach(V(6, 4, -62), elbow: V(1, -0.6, 0)),
                  const Arm.chest(V(24, 30, 14), elbow: V(0.6, -1, 0)),
                  const Arm.chest(V(24, 13, 8), elbow: V(0.6, -1, 0)),
                ),
                down: 15,
                back: 25,
                forward: 60,
                nod: -22,
                floor: 30,
                feet: 9,
              ),
            )
            .mid,
        half: 78,
        plate: 15,
      );
  }),
  for (final (name, g) in [('clean', 27.0), ('snatch', 46.0)]) ...{
    '$name-shrug': Picture(Eye(35, 9), (s) {
      final wide = g > 40;
      s.barbell(
        s
            .man(
              stand(
                Arm.reach(
                  V(g - 18, 10, wide ? -56 : -62),
                  elbow: const V(1, -0.2, 0),
                ),
                shrug: s.pick(0, 3, 6.5),
                forward: s.pick(14, 10, 6),
                back: 8,
                down: 3,
                nod: -4,
              ),
            )
            .mid,
        plates: 2,
      );
    }),
    for (final (kind, depth) in [('', 46.0), ('power-', 15.0)])
      '$kind$name-blocks': Picture(Eye(35, 9), (s) {
        final wide = g > 40;
        final z = wide ? 60.0 : 53.0;
        _blocks(s, z - 17);
        final f = s.man(
          s.pick(
            stand(
              Arm(V(g, 14, z), elbow: const V(1, -0.2, 0)),
              down: wide ? 16 : 13,
              back: 26,
              forward: 46,
              nod: -22,
            ),
            stand(
              Arm(V(g, 13, 112), elbow: const V(1, -0.1, 0.9)),
              back: 2,
              forward: 3,
              heels: 7,
            ),
            wide
                ? stand(
                    Arm.chest(
                      V(
                        g,
                        -4 - sin(depth * 0.52 * pi / 180) * 34,
                        36 + 57.7 - (1 - cos(depth * 0.52 * pi / 180)) * 40,
                      ),
                      elbow: const V(1, -0.1, 0),
                    ),
                    down: depth,
                    back: depth * 0.5,
                    forward: depth * 0.52,
                    nod: -depth * 0.3,
                    feet: 16,
                    toes: 0.5,
                  )
                : stand(
                    const Arm.chest(V(20, 12.5, 37), elbow: V(0.25, 1, 0.45)),
                    down: depth,
                    back: depth * 0.5,
                    forward: depth * 0.52,
                    nod: -depth * 0.3,
                    feet: 16,
                    toes: 0.5,
                  ),
          ),
        );
        s.barbell(f.mid, plates: 2);
      }),
  },

  // ---- Chains
  'chain-press': Picture(Eye(46, 18), (s) {
    s.bench(benchTop);
    final f = s.man(
      onBench(
        Arm.chest(
          V(s.pick(21, 27, 31), s.pick(63, 40, 18), 27),
          elbow: const V(1, -0.6, -0.4),
        ),
      ),
    );
    for (final h in [f.rightFist, f.leftFist]) {
      _chain(s, h);
    }
  }),
  'chain-extension': Picture(Eye(52, 18), (s) {
    s.bench(benchTop);
    final f = s.man(
      onBench(
        Arm.chest(
          s.pick(const V(14, 30, 64), const V(14, 54, 60), const V(15, 63, 44)),
          elbow: const V(0.1, 1, 0.3),
        ),
      ),
    );
    for (final h in [f.rightFist, f.leftFist]) {
      _chain(s, h);
    }
  }),

  // ---- Cables
  'cable-judo-flip': Picture(Eye(20, 9), (s) {
    final pulley = s.tower(const V(112, 0, 0), const V(-1, 0, 0), pulley: 16);
    final hands = s.pick(
      const V(50, 22, 88),
      const V(18, 34, 142),
      const V(-34, 44, 84),
    );
    final f = s.man(
      stand(
        Arm(hands + const V(3, 0, 2), elbow: const V(1, 0, -0.5), bar: V.up),
        left: Arm(
          hands - const V(3, 0, 2),
          elbow: const V(-1, 0, -0.5),
          bar: V.up,
        ),
        twist: s.pick(44, 8, -40),
        forward: s.pick(8, 6, 30),
        bend: s.pick(0, 0, 16),
        down: s.pick(10, 8, 14),
        feet: 27,
      ),
    );
    s.cable(f.mid, pulley);
  }),
  'rope-rear-delt-row': Picture(Eye(52, 12), (s) {
    _lowRow(s);
    final f = s.man(
      _rowSeat(
        s.pick(
          const Arm.reach(V(-8, 62, -10), elbow: V(1, 0, 0)),
          const Arm.chest(V(14, 42, 28), elbow: V(1, -0.3, 0.1)),
          const Arm.chest(V(22, 20, 30), elbow: V(1, -0.6, 0.1)),
        ),
      ),
    );
    s
      ..cable(f.rightFist, const V(0, 150, 56))
      ..cable(f.leftFist, const V(0, 150, 56));
  }),
  'low-row-to-neck': Picture(Eye(58, 12), (s) {
    _lowRow(s);
    final f = s.man(
      _rowSeat(
        s.pick(
          const Arm.reach(V(-8, 62, -10), elbow: V(1, 0, 0)),
          const Arm.chest(V(12, 40, 36), elbow: V(1, -0.2, 0.5)),
          const Arm.chest(V(16, 17, 42), elbow: V(1, -0.4, 0.5)),
        ),
      ),
    );
    s
      ..cable(f.rightFist, const V(0, 150, 56))
      ..cable(f.leftFist, const V(0, 150, 56));
  }),
  'crossed-pulldown': Picture(Eye(20, 8), (s) {
    final r = s.tower(
      const V(108, 0, 0),
      const V(-1, 0, 0),
      pulley: 196,
      height: 210,
    );
    final l = s.tower(
      const V(-108, 0, 0),
      const V(1, 0, 0),
      pulley: 196,
      height: 210,
    );
    final f = s.man(
      stand(
        s.pick(
          const Arm.chest(V(-10, 14, 94), elbow: V(1, 0.4, 0)),
          const Arm.chest(V(33, 8, 74), elbow: V(1, 0, -0.6)),
          const Arm.chest(V(30, 5, 38), elbow: V(1, -0.2, -1)),
        ),
        feet: 15,
      ),
    );
    // Each hand holds the cable of the other side.
    s
      ..cable(f.rightFist, l)
      ..cable(f.leftFist, r);
  }),
  'high-pulley-side-bend': Picture(Eye(14, 8), (s) {
    final pulley = s.tower(const V(100, 0, 0), const V(-1, 0, 0), pulley: 188);
    final f = s.man(
      stand(
        const Arm.chest(V(31, 5, 41), elbow: V(0.2, -0.2, -1), bar: V.front),
        left: onHip,
        side: s.pick(-12, 8, 28),
        feet: 15,
      ),
    );
    s.cable(f.rightFist, pulley);
  }),
  'pallof-press-rotation': Picture(Eye(18, 10), (s) {
    final pulley = s.tower(const V(118, 0, 0), const V(-1, 0, 0), pulley: 136);
    final hands = s.pick(
      const V(4, 20, 136),
      const V(0, 62, 136),
      const V(-46, 44, 136),
    );
    final f = s.man(
      stand(
        Arm(hands + const V(3, 0, 0), elbow: const V(1, -0.2, -0.6), bar: V.up),
        left: Arm(
          hands - const V(3, 0, 0),
          elbow: const V(-1, -0.2, -0.6),
          bar: V.up,
        ),
        twist: s.pick(0, 0, -44),
        feet: 16,
        down: 4,
      ),
    );
    s.cable(f.mid, pulley);
  }),
  'one-arm-low-row-standing': Picture(Eye(64, 9), (s) {
    final pulley = s.tower(
      const V(0, 150, 0),
      const V(0, -1, 0),
      pulley: 24,
      height: 160,
    );
    final f = s.man(
      stand(
        s.pick(
          const Arm.reach(V(-6, 54, -34), bar: V.right),
          const Arm.chest(V(17, 34, 14), bar: V.up),
          const Arm.chest(V(22, 10, 5), bar: V.front),
        ),
        left: onHip,
        twist: s.pick(-14, 0, 8),
        down: 14,
        back: 4,
        forward: 14,
        nod: -6,
        rightLeg: const Leg(V(12, -34, 11), toes: V(0.2, 1, -0.2)),
        leftLeg: const Leg(V(-12, 30, ankleHeight)),
      ),
    );
    s.cable(f.rightFist, pulley);
  }),
  'cable-shoulder-press-alternating': Picture(Eye(24, 8), (s) {
    const low = Arm.chest(V(29, 4, 38), elbow: V(1, 0.1, -1)),
        high = Arm.chest(V(20, 0, 100), elbow: V(1, 0.1, -1));
    final f = s.man(
      stand(
        s.pick(high, low, low),
        left: s.pick(low, low, high).mirrored,
        feet: 16,
      ),
    );
    s
      ..cable(f.rightFist, const V(44, -26, 4))
      ..cable(f.leftFist, const V(-44, -26, 4));
  }),

  // ---- Bands
  'band-good-morning': Picture(Eye(60, 9), (s) {
    final f = s.man(
      _hinge(
        const Arm.chest(V(20, 9, 38), elbow: V(0.4, 0.4, -1)),
        s.pick(72, 40, 3),
      ),
    );
    s
      ..band([f.chest(7, -7, 41), f.rightFist, const V(11, 8, 2)])
      ..band([f.chest(-7, -7, 41), f.leftFist, const V(-11, 8, 2)]);
  }),
  'band-good-morning-pull': Picture(Eye(64, 9), (s) {
    _pole(s, const V(0, -140, 0), height: 80);
    final f = s.man(
      _hinge(
        const Arm.chest(V(12, 11, 34), elbow: V(0.6, 0.4, -1)),
        s.pick(72, 40, 3),
      ),
    );
    s
      ..band([f.chest(7, -7, 40), const V(1, -136, 30)])
      ..band([f.chest(-7, -7, 40), const V(-1, -136, 30)]);
  }),
  'band-hip-adduction': Picture(Eye(12, 9), (s) {
    _pole(s, const V(96, 0, 0), height: 120);
    final ankle = s.pick(
      const V(44, 0, 14),
      const V(18, 8, 12),
      const V(-16, 20, 13),
    );
    s
      ..man(
        stand(
          onHip.mirrored,
          left: onHip,
          rightLeg: Leg(ankle, toes: const V(0.1, 1, 0)),
          leftLeg: const Leg(V(-6, 0, ankleHeight)),
        ),
      )
      ..band([ankle + const V(3, 0, 2), const V(94, 0, 16)]);
  }),
  'band-hip-flexion': Picture(Eye(66, 9), (s) {
    _pole(s, const V(0, -96, 0), height: 110);
    final ankle = s.pick(
      const V(9, -12, 11),
      const V(9, 14, 34),
      const V(9, 36, 50),
    );
    s
      ..man(
        stand(
          onHip.mirrored,
          rightLeg: Leg(ankle, toes: const V(0, 1, -0.1)),
          leftLeg: const Leg(V(-8, 0, ankleHeight)),
        ),
      )
      ..band([ankle + const V(0, -4, 2), const V(0, -92, 16)]);
  }),
  'band-hip-lift': Picture(Eye(56, 14), (s) {
    final up = s.pick(0.0, 11.0, 22.0);
    final f = s.man(
      supine(
        beside,
        hips: up,
        raise: -up * 1.2,
        nod: up * 0.7 + 4,
        rightLeg: planted(y: 44),
      ),
    );
    s
      ..box(const V(58, 6, 5), const V(14, 22, 10))
      ..box(const V(-58, 6, 5), const V(14, 22, 10))
      ..band([
        const V(58, 4, 10),
        f.hip(13, 9, 2),
        f.hip(5, 13, 2),
        f.hip(-5, 13, 2),
        f.hip(-13, 9, 2),
        const V(-58, 4, 10),
      ]);
  }),
  'band-skull-crusher': Picture(Eye(58, 14), (s) {
    s.bench(benchTop);
    final f = s.man(
      onBench(
        Arm.chest(
          s.pick(const V(13, 26, 63), const V(13, 52, 60), const V(14, 63, 44)),
          elbow: const V(0.1, 1, 0.3),
        ),
      ),
    );
    s
      ..band([f.rightFist, const V(10, -108, 8)])
      ..band([f.leftFist, const V(-10, -108, 8)]);
  }),
  'band-bench-press': Picture(Eye(48, 16), (s) {
    s.bench(benchTop);
    final f = s.man(
      onBench(
        Arm.chest(
          V(s.pick(30, 26, 19), s.pick(16, 40, 63), 28),
          elbow: const V(1, -0.6, -0.4),
        ),
      ),
    );
    s
      ..band([f.rightFist, const V(20, -90, 4)])
      ..band([f.leftFist, const V(-20, -90, 4)]);
  }),
  for (final (name, m) in [
    ('band-external-rotation', 1.0),
    ('band-internal-rotation', -1.0),
  ])
    name: Picture(Eye(14, 12), (s) {
      _pole(s, V(-104 * m, 14, 0), height: 124);
      final a = s.pick(-62.0, 0.0, 62.0) * m * pi / 180;
      final f = s.man(
        stand(
          Arm.chest(
            V(22 + 34 * sin(a), 2 + 34 * cos(a), 5),
            elbow: const V(0.3, -0.5, -1),
            bar: V.up,
          ),
          left: onHip,
        ),
      );
      s.band([f.rightFist, V(-101 * m, 14, 112)]);
    }),
  'band-lateral-raise': Picture(Eye(20, 9), (s) {
    _bandUnderFeet(
      s,
      s.man(
        stand(
          Arm.reach(
            sideways(s.pick(8, 48, 88)) * 62,
            bar: V.front,
            elbow: const V(0.2, -1, 0.3),
          ),
        ),
      ),
    );
  }),
  'band-shoulder-press': Picture(Eye(26, 9), (s) {
    _bandUnderFeet(
      s,
      s.man(
        stand(
          Arm.chest(
            s.pick(const V(29, 5, 38), const V(33, 2, 68), const V(20, 0, 101)),
            elbow: const V(1, 0.1, -1),
          ),
        ),
      ),
      x: 13,
    );
  }),
  'band-overhead-triceps': Picture(Eye(66, 9), (s) {
    final f = s.man(
      stand(
        Arm.chest(
          s.pick(const V(8, -21, 56), const V(8, -14, 84), const V(9, 1, 100)),
          elbow: const V(0.4, 1, 1),
        ),
        rightLeg: const Leg(V(11, 14, ankleHeight)),
        leftLeg: const Leg(V(-11, -18, 9)),
      ),
    );
    s
      ..band([f.rightFist, const V(-9, -24, 2)])
      ..band([f.leftFist, const V(-11, -24, 2)]);
  }),
  'band-ez-curl': Picture(Eye(50, 9), (s) {
    final a = s.pick(-84.0, -8.0, 56.0) * pi / 180;
    final f = s.man(
      stand(
        Arm.chest(
          V(13, 1 + 35 * cos(a), 3 + 35 * sin(a)),
          elbow: const V(0.4, -0.6, -1),
          bar: -V.right,
        ),
      ),
    );
    s
      ..barbell(f.mid, half: 56, plate: 10, ez: true)
      ..band([f.mid + V.right * 30, const V(12, 4, 2)])
      ..band([f.mid - V.right * 30, const V(-12, 4, 2)]);
  }),
  'band-seated-leg-curl': Picture(Eye(64, 10), (s) {
    s.bench(const V(0, -22, 45), length: 90);
    _pole(s, const V(0, 160, 0), height: 80);
    final ankle = s.pick(
      const V(9, 84, 34),
      const V(9, 70, 18),
      const V(9, 42, 15),
    );
    s
      ..man(
        Pose(
          hips: const V(0, 0, 55),
          up: lean(-12),
          front: lean(78),
          right: const Arm(V(18, -20, 46), elbow: V(0.6, -1, 0), bar: V.front),
          rightLeg: Leg(ankle, knee: V.up, toes: const V(0, 0.8, 0.7)),
        ),
      )
      ..band([ankle + const V(0, -4, 3), const V(0, 156, 26)])
      ..band([ankle.mirrored + const V(0, -4, 3), const V(0, 156, 26)]);
  }),

  // ---- Neck
  'neck-plate-face-up': Picture(Eye(70, 10), (s) {
    s.bench(const V(0, -10, 45), length: 112);
    final nod = s.pick(-26.0, 0.0, 26.0);
    final f = Figure(onBench(idle));
    final up = f.chestUp.turned(V.right, -nod),
        front = f.chestFront.turned(V.right, -nod);
    final at = f.chest(0, -1, 37) + up * 23 + front * 13.5;
    s
      ..disc(at, front, r: 13)
      ..man(
        supine(
          Arm(
            at + const V(15, 2, 0),
            elbow: const V(1, 0.4, -0.2),
            bar: V.front,
          ),
          on: 45,
          nod: nod,
          rightLeg: planted(x: 25, y: 40),
        ),
      );
  }),
  'neck-plate-face-down': Picture(Eye(70, 10), (s) {
    s.bench(const V(0, -10, 45), length: 112);
    final nod = s.pick(22.0, 0.0, -24.0);
    final p = prone(idle, hips: const V(0, 0, 55.5), tilt: 0);
    final f = Figure(p);
    final up = f.chestUp.turned(f.chestRight, -nod),
        front = f.chestFront.turned(f.chestRight, -nod);
    final at = f.chest(0, -1, 37) + up * 21 - front * 12;
    s
      ..disc(at, front, r: 13)
      ..man(
        prone(
          Arm(
            at + const V(15, 0, 0),
            elbow: const V(1, -0.2, -0.6),
            bar: V.front,
          ),
          hips: p.hips,
          tilt: 0,
          nod: nod,
          rightLeg: const Leg(
            V(10, -82, 40),
            knee: V(0, 0.2, -1),
            toes: V(0, 0, -1),
          ),
        ),
      );
  }),
  'neck-harness': Picture(Eye(66, 10), (s) {
    s.bench(const V(0, -20, 45), length: 90);
    final nod = s.pick(24.0, 4.0, -20.0);
    final f = s.man(
      sit(
        const Arm(
          V(17, 32, 68),
          elbow: V(1, -0.4, 0.4),
          hand: Hand.flat,
          fingers: V(0, 1, -0.2),
        ),
        forward: 52,
        bend: 6,
        nod: nod,
        feet: 24,
      ),
    );
    final up = f.chestUp.turned(f.chestRight, -nod),
        front = f.chestFront.turned(f.chestRight, -nod);
    final skull = f.chest(0, -1, 37) + up * 24 + front * 2;
    final low = V(0, skull.y + 4, skull.z - 58);
    s
      ..band([skull + V.right * 8, low + const V(0, 0, 16)])
      ..band([skull - V.right * 8, low + const V(0, 0, 16)])
      ..disc(low, V.right, r: 14);
  }),
};

void _chain(Stage s, V hand) {
  // Links down to the floor.
  final n = (hand.z / 9).floor();
  for (var i = 0; i < n; i++) {
    s.solids.add(
      Ring(
        800 + s.solids.length,
        V(hand.x, hand.y, hand.z - 7 - i * 9),
        i.isEven ? V.right : V.front,
        4.4,
        1.3,
      ),
    );
  }
  s.solids.add(
    Limb(799, V(hand.x - 9, hand.y, 3), V(hand.x + 9, hand.y + 4, 3), 3, 3),
  );
}

void _lowRow(Stage s) => s
  ..bench(const V(0, -10, 32), length: 70, width: 34)
  ..box(const V(0, 84, 30), const V(54, 6, 34), ay: const V(0, 1, 0.3))
  ..box(const V(0, 160, 60), const V(30, 18, 120))
  ..post(const V(0, 20, 4), const V(0, 150, 4), 7);

Pose _rowSeat(Arm arm) => Pose(
  hips: const V(0, 0, 42),
  up: lean(3),
  front: lean(93),
  right: arm,
  rightLeg: const Leg(V(12, 74, 28), toes: V(0.1, 0.3, 1), knee: V(0.1, 0, 1)),
);
