import 'dart:math';

import 'body.dart';
import 'pen.dart';
import 'scenes_barbell.dart';
import 'solids.dart';
import 'stage.dart';

/// [degrees] from straight down, out to the side.
V sideways(double degrees, [double front = 0.08]) =>
    V(sin(degrees * pi / 180), front, -cos(degrees * pi / 180));

/// [degrees] from straight down, to the front.
V forwards(double degrees, [double x = 0]) =>
    V(x, sin(degrees * pi / 180), -cos(degrees * pi / 180));

/// A free arm beside the body.
const idle = Arm.chest(
  V(-27, 4, -27),
  elbow: V(-1, -0.6, 0),
  hand: Hand.relaxed,
);
const onHip = Arm.chest(
  V(-20, 8, -8),
  elbow: V(-1, -0.5, 0),
  hand: Hand.flat,
  fingers: V(1, 0.4, -0.4),
);

Arm _hang([double far = 64]) =>
    Arm.reach(V(0.04, 0.04, -1) * far, elbow: const V(0.6, -1, 0));

/// Bent over with a straight back.
Pose bentOver(Arm right, {Arm? left, double twist = 0, double forward = 66}) =>
    stand(
      right,
      left: left,
      down: 13,
      back: 25,
      forward: forward,
      nod: -22,
      twist: twist,
      feet: 14,
    );

/// Sitting bent over the thighs.
Pose sitFolded(Arm right, {Arm? left}) =>
    sit(right, left: left, forward: 58, bend: 16, nod: -14, feet: 9, reach: 34);

/// Kneeling behind a bench with the forearms across it.
Pose _forearmsOnBench(double cock, bool palmsUp) => Pose(
  hips: const V(0, -40, 42),
  up: lean(34),
  front: lean(124),
  bend: 10,
  nod: -6,
  right: Arm(
    V(13, 21, 53),
    elbow: const V(0.4, -1, -0.6),
    cock: cock,
    bar: palmsUp ? -V.right : V.right,
  ),
  left: Arm(
    V(-13, 21, 53),
    elbow: const V(-0.4, -1, -0.6),
    cock: cock,
    bar: palmsUp ? -V.right : V.right,
  ),
  rightLeg: const Leg(V(13, -72, 5), toes: V(0, -1, -0.05)),
);

Pose _forearmsOnThighs(double cock, bool palmsUp, {bool oneArm = false}) => sit(
  Arm(
    const V(15, 52, 63),
    elbow: const V(0.3, -1, -0.8),
    cock: cock,
    bar: palmsUp ? -V.right : V.right,
  ),
  left: oneArm
      ? const Arm(
          V(-17, 24, 68),
          elbow: V(-1, -0.4, 0),
          hand: Hand.flat,
          fingers: V(0.3, 1, -0.2),
        )
      : null,
  forward: 32,
  bend: 14,
  nod: -8,
  feet: 15,
  reach: 38,
);

const _curl = (-48.0, 0.0, 48.0);

final dumbbellPictures = <String, Picture>{
  'seated-lateral-raise': Picture(Eye(20, 9), (s) {
    s.bench(const V(0, 0, 45), along: V.right, length: 76);
    s.dumbbells(
      s.man(
        sit(
          Arm.reach(
            sideways(s.pick(8, 48, 88)) * 62,
            bar: V.front,
            elbow: const V(0.2, -1, 0.3),
          ),
          feet: 14,
        ),
      ),
    );
  }),
  'one-arm-lateral-raise': Picture(Eye(20, 8), (s) {
    final f = s.man(
      stand(
        Arm.reach(
          sideways(s.pick(8, 48, 88)) * 62,
          bar: V.front,
          elbow: const V(0.2, -1, 0.3),
        ),
        left: onHip,
      ),
    );
    s.dumbbell(f.rightFist, V.front);
  }),
  'front-then-side-raise': Picture(Eye(38, 8), (s) {
    s.dumbbells(
      s.man(
        stand(
          s.pick(
            Arm.reach(
              forwards(88) * 62,
              bar: V.right,
              elbow: const V(1, -0.3, 0),
            ),
            _hang(),
            Arm.reach(
              sideways(88) * 62,
              bar: V.front,
              elbow: const V(0.2, -1, 0.3),
            ),
          ),
        ),
      ),
    );
  }),
  'side-to-front-raise': Picture(Eye(38, 8), (s) {
    s.dumbbells(
      s.man(
        stand(
          s.pick(
            _hang(),
            Arm.reach(
              sideways(88) * 62,
              bar: V.front,
              elbow: const V(0.2, -1, 0.3),
            ),
            Arm.reach(
              forwards(88, 0.05) * 62,
              bar: V.up,
              elbow: const V(1, -0.3, 0),
            ),
          ),
        ),
      ),
    );
  }),
  'scaption': Picture(Eye(32, 8), (s) {
    final a = s.pick(8.0, 48.0, 90.0) * pi / 180;
    s.dumbbells(
      s.man(
        stand(
          Arm.reach(
            V(sin(a) * 0.55, sin(a) * 0.84, -cos(a)) * 62,
            bar: s.pick(V.front, V.up, V.up),
            elbow: const V(0.6, -1, 0),
          ),
        ),
      ),
    );
  }),
  'front-raise-overhead-dumbbells': Picture(Eye(52, 8), (s) {
    s.dumbbells(
      s.man(
        stand(
          Arm.reach(
            forwards(s.pick(10, 90, 174)) * 63,
            elbow: const V(1, -0.2, 0),
          ),
        ),
      ),
    );
  }),
  'one-dumbbell-front-raise': Picture(Eye(48, 8), (s) {
    final f = s.man(
      stand(
        Arm.reach(
          forwards(s.pick(12, 55, 98), -0.24) * 62,
          elbow: const V(1, -0.2, 0),
          bar: V.up,
        ),
        feet: 18,
      ),
    );
    s.dumbbell(
      f.mid + forwards(s.pick(12, 55, 98)) * 7,
      forwards(s.pick(12, 55, 98)),
    );
  }),
  'around-the-worlds': Picture(Eye(38, 26), (s) {
    s.bench(benchTop);
    final a = s.pick(12.0, 90.0, 162.0) * pi / 180;
    s.dumbbells(
      s.man(
        onBench(
          Arm.reach(
            V(sin(a) + 0.12, cos(a), 0.05) * 58,
            elbow: const V(1, -0.6, 0.3),
            bar: s.pick(V.right, V.front, V.right),
          ),
        ),
      ),
    );
  }),
  'palms-in-row': Picture(Eye(58, 9), (s) {
    s.dumbbells(
      s.man(
        bentOver(
          s.pick(
            Arm.reach(const V(0, 0, -64), bar: V.front),
            Arm.chest(
              const V(20, 28, 14),
              bar: V.front,
              elbow: const V(0.4, -1, 0),
            ),
            Arm.chest(
              const V(21, 6, 4),
              bar: V.front,
              elbow: const V(0.4, -1, 0),
            ),
          ),
        ),
      ),
    );
  }),
  'dumbbell-calf-raise': Picture(Eye(48, 9), (s) {
    s.box(const V(0, 13, 4), const V(50, 22, 8));
    final h = s.pick(0.0, 5.5, 11.0);
    s.dumbbells(
      s.man(
        stand(
          Arm.reach(const V(0.1, 0, -1) * 65, bar: V.front),
          floor: 3 + h,
          rightLeg: Leg(V(10, 0, 11 + h), toes: V(0.1, 1, 0.3 - h * 0.08)),
        ),
      ),
    );
  }),
  'close-grip-dumbbell-press': Picture(Eye(50, 20), (s) {
    s.bench(benchTop);
    s.dumbbells(
      s.man(
        onBench(
          Arm.chest(
            V(7.6, s.pick(19, 41, 63), 25),
            bar: V.front,
            elbow: const V(0.7, -0.6, -1),
          ),
        ),
      ),
    );
  }),
  'neutral-dumbbell-press': Picture(Eye(50, 20), (s) {
    s.bench(benchTop);
    s.dumbbells(
      s.man(
        onBench(
          Arm.chest(
            V(s.pick(23, 21, 18), s.pick(12, 38, 63), 26),
            bar: V.front,
            elbow: const V(0.6, -0.6, -1),
          ),
        ),
      ),
    );
  }),
  'dumbbell-floor-press': Picture(Eye(50, 20), (s) {
    s.dumbbells(
      s.man(
        supine(
          Arm.chest(
            V(s.pick(30, 26, 18), s.pick(19, 42, 63), 27),
            elbow: const V(1, -0.6, -0.4),
          ),
          rightLeg: planted(y: 46),
        ),
      ),
    );
  }),
  'cuban-press': Picture(Eye(24, 8), (s) {
    s.dumbbells(
      s.man(
        stand(
          s.pick(
            const Arm.chest(V(47, 8, 1), elbow: V(1, -0.2, 1)),
            const Arm.chest(V(47, 2, 68), elbow: V(1, 0, -1)),
            const Arm.chest(V(20, 0, 100), elbow: V(1, 0, -1)),
          ),
        ),
      ),
    );
  }),
  'dumbbell-clean': Picture(Eye(38, 9), (s) {
    s.dumbbells(
      s.man(
        s.pick(
          stand(
            const Arm(V(21, 10, 20), elbow: V(1, -0.2, 0)),
            down: 44,
            back: 26,
            forward: 48,
            nod: -25,
          ),
          stand(
            const Arm.chest(V(24, 12, 4), elbow: V(1, -0.2, 0.9)),
            heels: 7,
            forward: 3,
          ),
          stand(
            const Arm.chest(
              V(19, 13, 35),
              elbow: V(0.2, 0.9, -0.6),
              bar: V.front,
            ),
            down: 14,
            back: 7,
            forward: 7,
          ),
        ),
      ),
    );
  }),
  'incline-dumbbell-row': Picture(Eye(62, 9), (s) {
    s.dumbbells(
      s.man(
        chestDown(
          s,
          42,
          s.pick(
            const Arm.reach(V(0, 4, -64), bar: V.front),
            const Arm.chest(V(21, 28, 13), bar: V.front, elbow: V(0.5, -1, 0)),
            const Arm.chest(V(22, 8, 4), bar: V.front, elbow: V(0.5, -1, 0)),
          ),
        ),
      ),
    );
  }),
  'middle-back-shrug': Picture(Eye(62, 9), (s) {
    s.dumbbells(
      s.man(
        chestDown(
          s,
          42,
          Arm.reach(
            V(0, 4, s.pick(-65, -61, -57)),
            bar: V.front,
            elbow: const V(1, -0.6, 0),
          ),
        ),
      ),
    );
  }),
  'front-incline-raise': Picture(Eye(62, 9), (s) {
    s.dumbbells(
      s.man(
        chestDown(
          s,
          42,
          Arm.reach(
            forwards(s.pick(4, 50, 100)) * 62,
            elbow: const V(1, -0.3, 0),
          ),
        ),
      ),
    );
  }),
  'incline-hammer-curl': Picture(Eye(55, 9), (s) {
    inclineFor(s, 50);
    final a = s.pick(-88.0, -5.0, 62.0) * pi / 180;
    final f = Figure(onIncline(idle, 50));
    final elbow = f.chest(18, -1, 33.5) + const V(3, 2, -30.5);
    s.dumbbells(
      s.man(
        onIncline(
          Arm(
            elbow + V(0, cos(a), sin(a)) * 35,
            bar: V(0, -sin(a), cos(a)),
            elbow: const V(0.1, -0.7, -0.7),
          ),
          50,
        ),
      ),
    );
  }),
  'seated-rear-delt-raise': Picture(Eye(28, 10), (s) {
    s.bench(const V(0, -16, 45), length: 70);
    s.dumbbells(
      s.man(
        sitFolded(
          Arm.reach(
            sideways(s.pick(4, 48, 88), 0.12) * s.pick(52, 58, 62),
            bar: V.front,
            elbow: const V(0.3, -1, 0.5),
          ),
        ),
      ),
    );
  }),
  'seesaw-press': Picture(Eye(22, 8), (s) {
    const low = Arm.chest(V(24, 9, 36), elbow: V(0.5, 0.4, -1)),
        high = Arm.chest(V(19, 0, 100), elbow: V(1, 0, -1));
    const middle = Arm.chest(V(31, 4, 66), elbow: V(1, 0, -1));
    s.dumbbells(
      s.man(
        stand(
          s.pick(high, middle, low),
          left: s.pick(low, middle, high).mirrored,
          side: s.pick(-6, 0, 6),
        ),
      ),
    );
  }),
  'spell-caster': Picture(Eye(12, 8), (s) {
    final x = s.pick(1.0, 0.0, -1.0);
    s.dumbbells(
      s.man(
        stand(
          Arm(
            s.pick(
              const V(48, 14, 104),
              const V(16, 40, 88),
              const V(-22, 32, 112),
            ),
            elbow: const V(0.6, -0.6, 0.4),
          ),
          left: Arm(
            s.pick(
              const V(22, 32, 112),
              const V(-16, 40, 88),
              const V(-48, 14, 104),
            ),
            elbow: const V(-0.6, -0.6, 0.4),
          ),
          twist: 34 * x,
          feet: 25,
          down: 6,
        ),
      ),
    );
  }),
  'standing-concentration-curl': Picture(Eye(28, 9), (s) {
    final f = s.man(
      stand(
        s.pick(
          const Arm.reach(V(-6, 4, -63)),
          const Arm.reach(V(-20, 26, -34), elbow: V(0.8, 0.4, -1)),
          const Arm.reach(V(-16, 14, -8), elbow: V(0.8, 0.6, -1)),
        ),
        left: const Arm(
          V(-17, 12, 66),
          elbow: V(-1, -0.4, 0),
          hand: Hand.flat,
          fingers: V(0.3, 0.6, -1),
        ),
        forward: 52,
        back: 22,
        down: 14,
        nod: -4,
        feet: 20,
      ),
    );
    s.dumbbell(f.rightFist, s.pick(V.right, V.right, const V(1, 0, 0.3)));
  }),
  'vertical-swing': Picture(Eye(58, 9), (s) {
    final f = s.man(
      s.pick(
        stand(
          const Arm.reach(V(-15, -22, -58), elbow: V(1, -0.2, 0), bar: V.up),
          down: 18,
          back: 27,
          forward: 54,
          nod: -16,
          feet: 20,
        ),
        stand(
          Arm.reach(
            forwards(88, -0.24) * 62,
            elbow: const V(1, -0.2, 0),
            bar: V.up,
          ),
          down: 4,
          back: 3,
          forward: 4,
          feet: 20,
        ),
        stand(
          Arm.reach(
            forwards(168, -0.24) * 62,
            elbow: const V(1, -0.2, 0),
            bar: V.up,
          ),
          heels: 8,
          feet: 20,
        ),
      ),
    );
    final d = s.pick(const V(0, -0.5, -1), V.front, const V(0, 0.2, 1)).unit;
    s.dumbbell(f.mid + d * 9, d);
  }),
  'lying-external-rotation': Picture(Eye(8, 16), (s) {
    s.bench(const V(-16, 0, 45), along: V.right, length: 150);
    final a = s.pick(-28.0, 20.0, 68.0) * pi / 180;
    final f = Figure(onSide(idle, left: idle, on: 45));
    final elbow = f.chest(20, 2, 4);
    s.dumbbell(
      s
          .man(
            onSide(
              Arm(
                elbow + V(0, cos(a), sin(a)) * 35,
                elbow: const V(1, -1, -0.2),
                bar: V.right,
              ),
              left: const Arm(
                V(-66, 12, 50),
                elbow: V(-1, 0.6, 0),
                hand: Hand.flat,
                fingers: V(-1, 0, 0),
              ),
              on: 45,
            ),
          )
          .rightFist,
      V.right,
    );
  }),
  'lying-rear-lateral-raise': Picture(Eye(35, 18), (s) {
    s.bench(const V(0, 20, 45), length: 130);
    final f = s.man(
      prone(
        Arm.reach(
          sideways(s.pick(6, 48, 90)) * 60,
          bar: V.front,
          elbow: const V(0.5, -0.5, -1),
        ),
        left: const Arm(V(-17, 62, 22), elbow: V(-1, -0.3, 0), bar: V.up),
        hips: const V(0, 0, 55.5),
        tilt: 0,
        nod: -8,
        rightLeg: const Leg(
          V(12, -70, 12),
          toes: V(0, 0.4, -1),
          knee: V(0, 0.4, -1),
        ),
      ),
    );
    s.dumbbell(f.rightFist, V.front);
  }),
  'incline-side-raise': Picture(Eye(8, 12), (s) {
    // Lying sideways on the back of the bench, which climbs to the figure's left.
    s.incline(const V(0, 0, 45), 40, facing: V.right);
    const u = V(-0.766, 0, 0.643);
    final a = s.pick(-20.0, 30.0, 80.0) * pi / 180;
    final n = const V(0.643, 0, 0.766);
    final f = s.man(
      Pose(
        hips: const V(0, 0, 45) + u * 14 + n * 17,
        up: u,
        front: V.front,
        right: Arm.reach(
          u * -14 + V.front * (58 * cos(a)) + n * (58 * sin(a)),
          elbow: const V(0.4, -0.6, -1),
          bar: V.right,
        ),
        left: const Arm(
          V(-52, 34, 92),
          elbow: V(-1, 0.4, 0),
          hand: Hand.relaxed,
        ),
        rightLeg: const Leg(
          V(62, 8, 8),
          knee: V(0.6, 0.6, 0.6),
          toes: V(0.6, 1, 0),
        ),
        leftLeg: const Leg(
          V(52, 26, 8),
          knee: V(0.6, 1, 0.6),
          toes: V(0.4, 1, 0),
        ),
      ),
    );
    s.dumbbell(f.rightFist, V.right);
  }),
  'dumbbell-box-jump': Picture(Eye(60, 9), (s) {
    s
      ..bench(const V(0, -8, 45), length: 60)
      ..box(const V(0, 96, 18), const V(56, 46, 36));
    final p = s.pick(
      sit(Arm.reach(const V(8, 6, -44), bar: V.front), forward: 18, reach: 30),
      Pose(
        hips: const V(0, 50, 118),
        up: lean(14),
        front: lean(104),
        right: const Arm.reach(V(6, 4, -62), bar: V.front),
        rightLeg: const Leg(V(12, 62, 54), toes: V(0.1, 1, -0.2)),
      ),
      Pose(
        hips: const V(0, 92, 124),
        up: lean(8),
        front: lean(98),
        right: const Arm.reach(V(6, 0, -64), bar: V.front),
        rightLeg: const Leg(V(12, 94, 44), toes: V(0.2, 1, 0)),
      ),
    );
    s.dumbbells(s.man(p));
  }),

  // ---- Wrists
  for (final up in [true, false]) ...{
    'bench-wrist-curl-${up ? 'up' : 'down'}-barbell': Picture(Eye(52, 16), (s) {
      s.bench(const V(0, 0, 45), along: V.right, length: 96, width: 30);
      s.barbell(
        s.man(_forearmsOnBench(s.pick(_curl.$1, _curl.$2, _curl.$3), up)).mid,
        half: 56,
        plate: 12,
      );
    }),
    'bench-wrist-curl-${up ? 'up' : 'down'}-dumbbell': Picture(Eye(52, 16), (
      s,
    ) {
      s.bench(const V(0, 0, 45), along: V.right, length: 96, width: 30);
      s.dumbbells(
        s.man(_forearmsOnBench(s.pick(_curl.$1, _curl.$2, _curl.$3), up)),
      );
    }),
    'seated-wrist-curl-${up ? 'up' : 'down'}-barbell': Picture(Eye(52, 12), (
      s,
    ) {
      s.bench(const V(0, -12, 45), length: 84);
      s.barbell(
        s.man(_forearmsOnThighs(s.pick(_curl.$1, _curl.$2, _curl.$3), up)).mid,
        half: 56,
        plate: 12,
      );
    }),
    'seated-wrist-curl-${up ? 'up' : 'down'}-dumbbell': Picture(Eye(52, 12), (
      s,
    ) {
      s.bench(const V(0, -12, 45), length: 84);
      s.dumbbells(
        s.man(_forearmsOnThighs(s.pick(_curl.$1, _curl.$2, _curl.$3), up)),
      );
    }),
    'seated-wrist-curl-${up ? 'up' : 'down'}-one-arm': Picture(Eye(52, 12), (
      s,
    ) {
      s.bench(const V(0, -12, 45), length: 84);
      s.dumbbell(
        s
            .man(
              _forearmsOnThighs(
                s.pick(_curl.$1, _curl.$2, _curl.$3),
                up,
                oneArm: true,
              ),
            )
            .rightFist,
        V.right,
      );
    }),
  },
  'seated-wrist-curl-cable': Picture(Eye(56, 12), (s) {
    s.bench(const V(0, -12, 45), length: 84);
    final f = s.man(
      _forearmsOnThighs(s.pick(_curl.$1, _curl.$2, _curl.$3), true),
    );
    s
      ..rod(f.mid - V.right * 26, f.mid + V.right * 26, 1.6)
      ..cable(f.mid, const V(0, 128, 8));
  }),
  'wrist-curl-behind-back': Picture(Eye(215, 10), (s) {
    final f = s.man(
      stand(
        Arm(
          const V(22, -17, 80),
          elbow: const V(1, -0.4, 0.2),
          cock: s.pick(0, 0, 0),
        ),
      ),
    );
    s.barbell(f.mid + V(0, -s.pick(0.0, 3.0, 6.0), s.pick(0.0, 2.0, 5.0)));
  }),
  'wrist-roller': Picture(Eye(50, 8), (s) {
    final f = s.man(
      stand(
        Arm.reach(
          forwards(86, -0.08) * 63,
          elbow: const V(1, -0.2, -0.4),
          cock: s.pick(0, 20, 0),
        ),
      ),
    );
    final low = s.pick(38.0, 68.0, 100.0);
    s
      ..rod(f.mid - V.right * 22, f.mid + V.right * 22, 2)
      ..cable(f.mid, V(0, f.mid.y, low))
      ..disc(V(0, f.mid.y, low - 12), V.right, r: 13);
  }),
  'calf-raise-on-dumbbell': Picture(Eye(58, 9), (s) {
    s
      ..solids.add(Rod(500, const V(-15, 9, 10), const V(15, 9, 10), 1.7))
      ..rod(const V(-40, 26, 0), const V(-40, 26, 128), 2.6)
      ..box(const V(-40, 26, 1.5), const V(34, 34, 3), edge: 1);
    for (final m in [1.0, -1.0]) {
      s.solids.add(Rod(500, V(15 * m, 9, 10), V(25 * m, 9, 10), 10, edge: 1));
    }
    // The balls of the feet stay on the handle.
    final z = s.mix(15, 29);
    final leg = Leg(V(7, -3, z), toes: V(0, 1, s.mix(0.1, -1.2)));
    s.man(
      Pose(
        hips: V(0, 0, z + 86.6),
        up: V.up,
        front: V.front,
        right: idle.mirrored,
        left: Arm(
          V(-40, 26, s.mix(110, 118)),
          elbow: const V(-0.6, -1, -0.6),
          bar: V.up,
        ),
        rightLeg: leg,
      ),
    );
  }),
  'lying-pronation': Picture(Eye(50, 17), (s) {
    s.bench(const V(0, 6, 45), length: 130);
    final p = prone(
      idle.mirrored,
      left: const Arm(V(6, 66, 52), elbow: V(-1, 0.4, 0), hand: Hand.relaxed),
      hips: const V(0, 0, 55.5),
      tilt: 0,
      nod: -4,
      rightLeg: const Leg(
        V(12, -70, 12),
        toes: V(0, 0.4, -1),
        knee: V(0, 0.4, -1),
      ),
    );
    // The upper arm stays level, the forearm turns up to the front.
    final a = s.mix(0, 88) * pi / 180;
    final elbow = Figure(p).chest(49, 0, 34);
    final f = s.man(
      Pose(
        hips: p.hips,
        up: p.up,
        front: p.front,
        nod: p.nod,
        right: Arm(
          elbow + V(0, sin(a), -cos(a)) * 35,
          elbow: const V(1, -0.1, -0.1),
        ),
        left: p.left,
        rightLeg: p.rightLeg,
      ),
    );
    s.dumbbell(f.rightFist, V.right);
  }),
};
