import 'dart:math';

import 'solids.dart';

/// Lengths in centimetres, for someone 180 cm tall.
const thighLength = 44.0;
const shinLength = 43.0;
const ankleHeight = 8.0;
const upperArmLength = 31.0;
const forearmLength = 27.0;

/// From the wrist to the middle of a fist.
const fistLength = 8.0;
const hipHeight = ankleHeight + shinLength + thighLength;
const _hipHalf = 9.5;

/// What a hand does.
enum Hand { fist, flat, relaxed }

/// What the place of a hand is counted from.
enum From { room, chest, shoulder }

/// How one arm is held. [grip] is where the middle of the fist is; the elbow
/// finds its own place, bent towards [elbow].
class Arm {
  const Arm(
    this.grip, {
    this.elbow = const V(0.3, -1, -0.4),
    this.hand = Hand.fist,
    this.bar = V.right,
    this.fingers,
    this.cock = 0,
  }) : from = From.room;

  /// [grip] as a place on the chest: right, front and up from the waist. The
  /// shoulder is at about (18, -1, 33.5).
  const Arm.chest(
    this.grip, {
    this.elbow = const V(0.3, -1, -0.4),
    this.hand = Hand.fist,
    this.bar = V.right,
    this.fingers,
    this.cock = 0,
  }) : from = From.chest;

  /// Stretched out from the shoulder: [grip] is a direction in the room times
  /// how far the fist is, 65 for a straight arm.
  const Arm.reach(
    this.grip, {
    this.elbow = const V(0.3, -1, -0.4),
    this.hand = Hand.fist,
    this.bar = V.right,
    this.fingers,
    this.cock = 0,
  }) : from = From.shoulder;

  const Arm._(
    this.grip,
    this.from,
    this.elbow,
    this.hand,
    this.bar,
    this.fingers,
    this.cock,
  );

  final From from;
  final V grip;
  final V elbow;
  final Hand hand;

  /// The direction of what the fist holds.
  final V bar;

  /// Where the fingers of a flat hand point.
  final V? fingers;

  /// Degrees the wrist bends: up for more than 0, with [grip] where the fist
  /// would be if it were straight.
  final double cock;

  Arm get mirrored => Arm._(
    grip.mirrored,
    from,
    elbow.mirrored,
    hand,
    bar.mirrored,
    fingers?.mirrored,
    cock,
  );

  Arm at(V place) => Arm._(place, From.room, elbow, hand, bar, fingers, cock);
}

/// How one leg is held: where the ankle is, which way the knee bends and where
/// the toes point.
class Leg {
  const Leg(this.ankle, {this.knee = V.front, this.toes = V.front});

  final V ankle, knee, toes;

  Leg get mirrored =>
      Leg(ankle.mirrored, knee: knee.mirrored, toes: toes.mirrored);
}

class Pose {
  const Pose({
    this.hips = const V(0, 0, hipHeight),
    this.up = V.up,
    this.front = V.front,
    this.bend = 0,
    this.twist = 0,
    this.side = 0,
    this.nod = 0,
    this.ear = 0,
    this.shrug = 0,
    this.reach = 0,
    required this.right,
    this._left,
    required this.rightLeg,
    this._leftLeg,
  });

  /// The middle between the hip joints.
  final V hips;

  /// The lower back's direction, and where the belly faces.
  final V up, front;

  /// How far the chest curls forward, turns to the right and leans to the right
  /// compared with the hips, and the head compared with the chest. Degrees.
  final double bend, twist, side, nod;

  /// How far the head leans to the right, in degrees, and how far the shoulders
  /// are pulled up and pushed forward, in centimetres.
  final double ear, shrug, reach;

  final Arm right;
  final Arm? _left;
  final Leg rightLeg;
  final Leg? _leftLeg;

  /// A side that is not given mirrors the other.
  Arm get left => _left ?? right.mirrored;
  Leg get leftLeg => _leftLeg ?? rightLeg.mirrored;
}

/// The groups the pen keeps apart.
abstract final class Part {
  static const torso = 1, head = 2, rightArm = 3, leftArm = 4;
  static const rightLeg = 5, leftLeg = 6, shorts = 7;
  static const rightHand = 8, leftHand = 9;

  /// The parts of a partner count on from here.
  static const partner = 10;

  /// Equipment counts on from here.
  static const gear = 20;
}

/// Where the parts of a posed figure ended up.
class Figure {
  Figure(this.pose, {bool partner = false})
    : _more = partner ? Part.partner : 0 {
    final u = pose.up.unit;
    final f = pose.front.across(u).unit;
    final r = f.cross(u);
    waist = pose.hips + u * 15 + f * 0.5;
    V move(V v) =>
        v.turned(r, -pose.bend).turned(u, -pose.twist).turned(f, pose.side);
    chestUp = move(u);
    chestFront = move(f);
    chestRight = move(r);
    hipUp = u;
    hipFront = f;
    hipRight = r;
    right = _placed(pose.right, 1);
    left = _placed(pose.left, -1);
  }

  Arm _placed(Arm a, double m) => switch (a.from) {
    From.room => a,
    From.chest => a.at(chest(a.grip.x, a.grip.y, a.grip.z)),
    From.shoulder => a.at(_shoulderAtRest(m) + a.grip),
  };

  V _shoulderAtRest(double m) =>
      chest(18 * m, -1 + pose.reach, 33.5 + pose.shrug);

  /// Added to every [Part], to keep two figures apart.
  final int _more;

  /// The arms, with their fists where they are in the room.
  late final Arm right, left;

  /// Where the fists are, bent wrists counted in.
  late final V rightFist = _fist(right, 1), leftFist = _fist(left, -1);

  /// Halfway between the fists.
  V get mid => rightFist.lerp(leftFist, 0.5);

  /// Where a partner can take hold.
  V get rightElbow => _elbow(right, 1);
  V get leftElbow => _elbow(left, -1);
  V get rightKnee => knee(pose.rightLeg, 1);
  V get leftKnee => knee(pose.leftLeg, -1);

  V _elbow(Arm arm, double m) => joint(
    shoulder(arm, m),
    arm.grip,
    upperArmLength,
    forearmLength + (arm.hand == Hand.flat ? 1 : fistLength),
    _onBody(arm.elbow),
  );

  V _fist(Arm arm, double m) {
    if (arm.cock == 0) return arm.grip;
    final elbow = _elbow(arm, m);
    final lower = (arm.grip - elbow).unit;
    return elbow + lower * forearmLength + _bent(arm, lower) * fistLength;
  }

  /// Where the hand points when the forearm points along [lower].
  static V _bent(Arm arm, V lower) {
    if (arm.cock == 0) return lower;
    final up = V.up.across(lower).unit, a = arm.cock * pi / 180;
    return lower * cos(a) + up * sin(a);
  }

  final Pose pose;
  late final V waist, chestUp, chestFront, chestRight;
  late final V hipUp, hipFront, hipRight;

  /// A place on the chest: right, front and up from the waist.
  V chest(double r, double f, double u) =>
      waist + chestRight * r + chestFront * f + chestUp * u;

  V hip(double r, double f, double u) =>
      pose.hips + hipRight * r + hipFront * f + hipUp * u;

  /// The joint in the middle of an arm or leg.
  static V joint(V from, V to, double l1, double l2, V towards) {
    final d = to - from;
    final n = min(d.length, l1 + l2 - 0.05);
    final u = d.unit;
    final a = (l1 * l1 - l2 * l2 + n * n) / (2 * n);
    final h = sqrt(max(0, l1 * l1 - a * a));
    var side = towards.across(u);
    if (side.length < 1e-3) side = V.front.across(u);
    return from + u * a + side.unit * h;
  }

  /// Hands and feet that were asked to go where they cannot reach.
  final problems = <String>[];

  void _check(String what, V from, V to, double reach) {
    final over = (to - from).length - reach;
    if (over > 0.5) problems.add('$what ${over.toStringAsFixed(0)} cm short');
  }

  void addTo(Scene s) {
    _torso(s);
    _arm(s, right, 1);
    _arm(s, left, -1);
    _leg(s, pose.rightLeg, 1);
    _leg(s, pose.leftLeg, -1);
    _strokes(s);
  }

  /// The few short lines that show muscles and folds.
  void _strokes(Scene s) {
    void belly(List<(double, double, double)> at, {double weight = 0.7}) =>
        s.stroke(_more + Part.torso, [
          for (final (r, f, u) in at)
            (chest(0, 0, u), chestRight * r + chestFront * f),
        ], weight: weight);
    // Down the middle of the belly and across it.
    belly([(0, 1, 15.5), (0, 1, 12), (0, 1, 10)]);
    belly([(0, 1, 6.5), (0, 1, 3), (0, 1, 1)]);
    for (final m in [1.0, -1.0]) {
      belly([(0.12 * m, 1, 11.2), (0.35 * m, 1, 10.7), (0.55 * m, 1, 11.4)]);
      belly([(0.12 * m, 1, 4.4), (0.35 * m, 1, 4), (0.5 * m, 1, 4.8)]);
      // Edge of the belly muscle, then the ribs beside it.
      belly([(0.75 * m, 1, 14), (0.72 * m, 1, 9), (0.8 * m, 1, 4)]);
      belly([(1.5 * m, 1, 15), (1.9 * m, 0.8, 13.5)]);
      belly([(1.5 * m, 1, 11), (2.0 * m, 0.8, 9)]);
      // Shoulder blade and the hollow of the back.
      belly([(0.35 * m, -1, 29), (0.75 * m, -1, 24), (1.3 * m, -1, 22)]);
      belly([(1.6 * m, -1, 16), (1.1 * m, -1, 10), (0.7 * m, -1, 6)]);
    }
    belly([(0, -1, 30), (0, -1, 22), (0, -1, 15)]);
    belly([(0, -1, 11), (0, -1, 6), (0, -1, 2)]);
    // Folds in the shorts.
    for (final m in [1.0, -1.0]) {
      s.stroke(_more + Part.shorts, [
        (hip(2 * m, 0, -4), hipFront),
        (hip(5 * m, 0, -2), hipFront + hipRight * (0.2 * m)),
        (hip(9 * m, 0, 1), hipFront + hipRight * (0.6 * m)),
      ], weight: 0.6);
      s.stroke(_more + Part.shorts, [
        (hip(4 * m, 0, -8), -hipFront),
        (hip(8 * m, 0, -10), -hipFront + hipRight * (0.3 * m)),
      ], weight: 0.6);
    }
    s.stroke(_more + Part.shorts, [
      (hip(0, 0, 3), -hipFront),
      (hip(0, 0, -3), -hipFront),
      (hip(0, 0, -7), -hipFront),
    ]);
  }

  void _torso(Scene s) {
    void egg(
      V c,
      double r1,
      double r2,
      double r3, {
      double melt = 1,
      V? along,
    }) => s.solids.add(
      Egg(
        _more + Part.torso,
        c,
        along: along ?? chestUp,
        front: chestFront,
        r1: r1,
        r2: r2,
        r3: r3,
        melt: melt,
      ),
    );
    // Ribs, waist and belly.
    egg(chest(0, 0, 18), 19, 15.5, 11, melt: 3);
    egg(waist + hipUp * -2, 17, 13.2, 9.6, melt: 5);
    for (final m in [1.0, -1.0]) {
      final out = chestRight * m;
      // Chest muscle, a wide egg that points to the armpit.
      egg(
        chest(8 * m, 6.6, 26.5),
        10.2,
        7.4,
        4.8,
        melt: 1.6,
        along: out + chestUp * 0.35,
      );
      // Side of the back, from the armpit to the waist.
      egg(
        chest(11.5 * m, -3, 19),
        15,
        6,
        8,
        melt: 1.5,
        along: chestUp + out * 0.22,
      );
      // Shoulder blade and lower back.
      egg(
        chest(7.5 * m, -7.5, 27),
        9.5,
        7,
        4.8,
        melt: 1.2,
        along: chestUp + out * 0.3,
      );
      egg(chest(3.4 * m, -7, 6), 15, 3.2, 3.2, melt: 1);
      // Side of the belly.
      egg(chest(9.8 * m, 3.2, 2), 9, 4, 6, melt: 1.2);
      for (final (i, up) in [14.5, 7.5, 0.5].indexed) {
        egg(chest(3.4 * m, 8.2 - i * 0.4, up), 4, 4, 2.6, melt: 2);
      }
      // From the neck to the shoulder.
      s.solids.add(
        Limb(
          _more + Part.torso,
          chest(3 * m, -2.5, 42),
          chest(15.5 * m, -2 + pose.reach, 35.5 + pose.shrug),
          4.4,
          4.2,
          melt: 2.5,
        ),
      );
      // Collar bone.
      s.solids.add(
        Limb(
          _more + Part.torso,
          chest(2.5 * m, 4.6, 34.6),
          chest(14 * m, 2, 36),
          1.7,
          1.5,
          melt: 2.2,
        ),
      );
    }
    final headUp = chestUp
        .turned(chestRight, -pose.nod)
        .turned(chestFront, pose.ear);
    final headFront = chestFront.turned(chestRight, -pose.nod);
    final neck = chest(0, -1, 37);
    s.solids.add(
      Limb(
        _more + Part.torso,
        neck,
        neck + headUp * 11 + headFront * 1.5,
        6,
        5.4,
        melt: 2.5,
      ),
    );
    // Skull and jaw. No face.
    final skull = neck + headUp * 21.5 + headFront * 2;
    s.solids
      ..add(
        Egg(
          _more + Part.head,
          skull,
          along: headUp,
          front: headFront,
          r1: 9.8,
          r2: 7.9,
          r3: 9.6,
          melt: 3,
        ),
      )
      ..add(
        Egg(
          _more + Part.head,
          skull + headUp * -5.5 + headFront * 2.6,
          along: headUp,
          front: headFront,
          r1: 8,
          r2: 6.2,
          r3: 6.6,
          melt: 4,
        ),
      );
    // Shorts: the seat, then one leg each in [_leg].
    void cloth(V c, double r1, double r2, double r3) => s.solids.add(
      Egg(
          _more + Part.shorts,
          c,
          along: hipUp,
          front: hipFront,
          r1: r1,
          r2: r2,
          r3: r3,
          melt: 3,
        )
        ..cutAt = hip(0, 0, 11)
        ..cutTowards = hipUp,
    );
    cloth(hip(0, 0, 3), 15, 16, 11.2);
    cloth(hip(7, -5, -3), 10, 8.5, 9);
    cloth(hip(-7, -5, -3), 10, 8.5, 9);
  }

  /// The shoulder rides up a little when the arm goes up.
  V shoulder(Arm arm, double m) {
    final rest = _shoulderAtRest(m);
    final lift = (arm.grip - rest).unit.dot(chestUp);
    return rest + (chestUp * 3.2 - chestRight * (2.4 * m)) * max(0, lift);
  }

  void _arm(Scene s, Arm arm, double m) {
    final group = _more + (m > 0 ? Part.rightArm : Part.leftArm);
    final top = shoulder(arm, m);
    final outer = forearmLength + (arm.hand == Hand.flat ? 1 : fistLength);
    _check(
      m > 0 ? 'right hand' : 'left hand',
      top,
      arm.grip,
      upperArmLength + outer,
    );
    final elbow = _elbow(arm, m);
    final lower = (arm.grip - elbow).unit;
    final wrist = elbow + lower * forearmLength;
    final upper = (elbow - top).unit;
    // The side the forearm folds to is where the biceps sits.
    var inside = lower.across(upper);
    if (inside.length < 0.12) inside = -_onBody(arm.elbow).across(upper);
    inside = inside.unit;
    void egg(
      V c,
      V along,
      V front,
      double r1,
      double r2,
      double r3,
      double melt,
    ) => s.solids.add(
      Egg(
        group,
        c,
        along: along,
        front: front,
        r1: r1,
        r2: r2,
        r3: r3,
        melt: melt,
      ),
    );
    s.solids.add(Limb(group, top, elbow, 5.4, 4.4, melt: 1.5));
    egg(
      top + upper * 4.5 + chestRight * (0.8 * m),
      upper,
      inside,
      10.5,
      7.7,
      7.8,
      0.6,
    );
    egg(top + upper * 18 + inside * 2.6, upper, inside, 9.5, 4.3, 4.6, 0.6);
    egg(top + upper * 15.5 - inside * 2.8, upper, inside, 12, 5, 4.6, 0.6);
    s.solids.add(Limb(group, elbow, wrist, 4.2, 2.9, melt: 1));
    egg(elbow + lower * 7.5 + inside * 0.9, lower, inside, 10.5, 5, 4.7, 1);
    final side = inside.cross(upper).unit;
    final beside = inside.cross(lower).unit;
    for (final k in [1.0, -1.0]) {
      // Between biceps and triceps, under the shoulder and along the forearm.
      s.stroke(group, [
        (top + upper * 14, side * k + inside * 0.1),
        (top + upper * 19, side * k - inside * 0.1),
        (top + upper * 25, side * k + inside * 0.15),
      ]);
      s.stroke(group, [
        (elbow + lower * 4, beside * k + inside * 0.5),
        (elbow + lower * 9, beside * k + inside * 0.2),
        (elbow + lower * 15, beside * k),
      ], weight: 0.7);
    }
    _hand(s, arm, wrist, _bent(arm, lower), m);
  }

  void _hand(Scene s, Arm arm, V wrist, V lower, double m) {
    final group = _more + (m > 0 ? Part.rightHand : Part.leftHand);
    switch (arm.hand) {
      case Hand.fist:
        final bar = _alongBar(arm.bar, lower);
        final knuckles = lower.cross(bar).unit;
        final grip = wrist + lower * fistLength;
        s.solids
          ..add(
            Egg(
              group,
              grip,
              along: bar,
              front: lower,
              r1: 5,
              r2: 3.9,
              r3: 4.4,
              melt: 1,
            ),
          )
          ..add(Limb(group, wrist, grip - lower * 2, 2.8, 3, melt: 1.5))
          // The thumb, over the fingers.
          ..add(
            Limb(
              group,
              grip + knuckles * 3 - bar * (3 * m) - lower * 1,
              grip + knuckles * 3.3 + bar * (1.5 * m) + lower * 1.5,
              1.4,
              1.2,
              melt: 0.4,
            ),
          );
      case Hand.flat:
        final to = (arm.fingers ?? lower).unit;
        final palm = wrist + to * 6;
        final across = to.cross(lower).length < 0.1
            ? to.cross(V.up)
            : to.cross(lower);
        s.solids
          ..add(
            Egg(
              group,
              palm,
              along: to,
              front: to.cross(across),
              r1: 6.5,
              r2: 4.4,
              r3: 2.2,
              melt: 1.5,
            ),
          )
          ..add(
            Egg(
              group,
              wrist + to * 13,
              along: to,
              front: to.cross(across),
              r1: 7,
              r2: 3.8,
              r3: 1.5,
              melt: 2,
            ),
          );
      case Hand.relaxed:
        s.solids
          ..add(
            Egg(
              group,
              arm.grip,
              along: lower,
              front: lower.cross(chestRight),
              r1: 7.5,
              r2: 2.4,
              r3: 4,
              melt: 1,
            ),
          )
          ..add(Limb(group, wrist, arm.grip + lower * 9, 2.4, 1.5, melt: 2));
    }
  }

  static V _alongBar(V bar, V lower) {
    final b = bar.across(lower);
    return (b.length < 0.2 ? V.up.across(lower) : b).unit;
  }

  /// Directions for elbows are given for someone standing; turn them along.
  V _onBody(V v) => chestRight * v.x + chestFront * v.y + chestUp * v.z;

  V hipJoint(double m) => hip(_hipHalf * m, 0, 0);

  V knee(Leg leg, double m) =>
      joint(hipJoint(m), leg.ankle, thighLength, shinLength, leg.knee);

  void _leg(Scene s, Leg leg, double m) {
    final group = _more + (m > 0 ? Part.rightLeg : Part.leftLeg);
    final top = hipJoint(m);
    _check(
      m > 0 ? 'right foot' : 'left foot',
      top,
      leg.ankle,
      thighLength + shinLength,
    );
    final bent = knee(leg, m);
    final thigh = (bent - top).unit;
    final shin = (leg.ankle - bent).unit;
    var front = (-shin).across(thigh);
    if (front.length < 0.12) front = leg.knee.across(thigh);
    front = front.unit;
    final out =
        front.cross(thigh).unit * (m * front.cross(thigh).dot(hipRight).sign);
    void egg(V c, V along, V f, double r1, double r2, double r3, double melt) =>
        s.solids.add(
          Egg(
            group,
            c,
            along: along,
            front: f,
            r1: r1,
            r2: r2,
            r3: r3,
            melt: melt,
          ),
        );
    s.solids.add(Limb(group, top, bent, 8.6, 5.4, melt: 2));
    egg(
      top + thigh * 24 + front * 2.4 + out * 3,
      thigh,
      front,
      17,
      4.8,
      5.2,
      0.8,
    );
    egg(
      top + thigh * 33 + front * 2 - out * 2.8,
      thigh,
      front,
      9,
      3.8,
      4.4,
      0.8,
    );
    egg(top + thigh * 21 + front * 4, thigh, front, 17, 4, 4, 0.8);
    egg(top + thigh * 23 - front * 3.4, thigh, front, 17, 5.6, 4.6, 0.8);
    // Knee cap, then the shin and the two heads of the calf.
    egg(
      bent + front * 1.8 - shin * 0.5,
      (thigh + shin).length < 0.1 ? thigh : thigh + shin,
      front,
      4.4,
      4,
      3.8,
      1,
    );
    var calf = (-thigh).across(shin);
    if (calf.length < 0.12) calf = -leg.knee.across(shin);
    calf = calf.length < 1e-3 ? -front : calf.unit;
    // The calf is always opposite the toes' side of the shin.
    if (calf.dot(front) > 0.3) calf = -front.across(shin).unit;
    s.solids.add(Limb(group, bent, leg.ankle, 4.5, 3, melt: 2));
    egg(
      bent + shin * 12 + calf * 2.6 + out * 1.7,
      shin,
      calf,
      10.5,
      3.6,
      4,
      0.8,
    );
    egg(bent + shin * 13 + calf * 2.6 - out * 1.7, shin, calf, 11, 3.6, 4, 0.8);
    // The sweep of the thigh, the drop above the knee, the back of the leg, the
    // edge of the calf and the shin.
    s
      ..stroke(group, [
        (top + thigh * 24, front + out * 0.7),
        (top + thigh * 30, front + out * 0.55),
        (top + thigh * 36, front + out * 0.8),
      ])
      ..stroke(group, [
        (top + thigh * 29, front - out * 0.5),
        (top + thigh * 35, front - out * 0.45),
        (top + thigh * 39, front - out * 0.9),
      ])
      ..stroke(group, [
        (top + thigh * 24, out - front * 0.5),
        (top + thigh * 31, out - front * 0.4),
        (top + thigh * 38, out - front * 0.6),
      ], weight: 0.7)
      ..stroke(group, [
        (bent + shin * 3, -front),
        (bent + shin * 9, -front),
        (bent + shin * 16, -front - out * 0.15),
      ], weight: 0.7);
    for (final k in [1.0, -1.0]) {
      s
        ..stroke(group, [
          (bent + shin * 8, out * k + front * 0.1),
          (bent + shin * 15, out * k - front * 0.1),
          (bent + shin * 23, out * k - front * 0.5),
        ])
        ..stroke(group, [
          (bent - thigh * 1, front + out * (0.9 * k)),
          (bent + shin * 2.5, front + out * (0.75 * k)),
          (bent + shin * 5, front + out * (0.3 * k)),
        ], weight: 0.7);
    }
    // Foot: heel, instep and toes.
    final toes = leg.toes.unit;
    var sole = shin.across(toes);
    if (sole.length < 0.1) sole = -front.across(toes);
    sole = sole.unit;
    final heel = leg.ankle + sole * 4 - toes * 3;
    s.solids
      ..add(Limb(group, leg.ankle, heel, 3.2, 3.3, melt: 1.5))
      ..add(
        Limb(
          group,
          leg.ankle + toes * 1.5,
          leg.ankle + toes * 11 + sole * 4.5,
          3.4,
          2.6,
          melt: 2,
        ),
      )
      ..add(
        Limb(group, heel, leg.ankle + toes * 12 + sole * 4.8, 3, 2.4, melt: 2),
      )
      ..add(
        Egg(
          group,
          leg.ankle + toes * 13.5 + sole * 5,
          along: toes,
          front: sole,
          r1: 5.5,
          r2: 4.4,
          r3: 2.4,
          melt: 1.5,
        ),
      );
    // This leg of the shorts, cut off above the knee.
    s.solids.add(
      Limb(
          _more + Part.shorts,
          top + thigh * 1,
          top + thigh * 26,
          10.4,
          9.6,
          melt: 3,
        )
        ..cutAt = top + thigh * 22
        ..cutTowards = thigh,
    );
  }
}
