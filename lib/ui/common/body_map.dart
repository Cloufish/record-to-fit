import 'dart:typed_data';

import 'package:flutter/foundation.dart' show mapEquals, setEquals;
import 'package:material_ui/material_ui.dart';

import '../../domain/muscles.dart';

/// Which view of the figure a muscle is drawn on.
enum BodySide { front, back }

/// The side that shows [m] best (some muscles appear on both sides).
BodySide sideFor(Muscle m) => switch (m) {
  Muscle.abdominals ||
  Muscle.abductors ||
  Muscle.adductors ||
  Muscle.biceps ||
  Muscle.chest ||
  Muscle.forearms ||
  Muscle.neck ||
  Muscle.quadriceps ||
  Muscle.shoulders => BodySide.front,
  Muscle.calves ||
  Muscle.glutes ||
  Muscle.hamstrings ||
  Muscle.lats ||
  Muscle.lowerBack ||
  Muscle.middleBack ||
  Muscle.traps ||
  Muscle.triceps => BodySide.back,
};

/// One drawable muscle area, in the 100 x 220 design space.
class BodyRegion {
  const BodyRegion(this.muscle, this.path);
  final Muscle muscle;
  final Path path;
}

const double _designWidth = 100;
const double _designHeight = 220;

/// Muscle regions for [side]; both body halves are included in each path.
List<BodyRegion> regionsFor(BodySide side) =>
    side == BodySide.front ? _frontRegions : _backRegions;

/// How far down the figure [m] sits on [side], from 0 (head) to 1 (feet).
double muscleCentre(Muscle m, BodySide side) {
  for (final r in regionsFor(side)) {
    if (r.muscle == m) return r.path.getBounds().center.dy / _designHeight;
  }
  return 0.5;
}

/// The base figure outline for [side].
Path silhouetteFor(BodySide side) => _silhouette;

/// 0 (untrained) to 5 (full accent) for an intensity in 0..1.
int intensityStep(double v) {
  if (v <= 0) return 0;
  return (v * 5).ceil().clamp(1, 5);
}

/// Simplified original front/back human figure with one region per muscle,
/// filled by [intensity] (0..1) and [highlighted] muscles in full accent.
class BodyMap extends StatelessWidget {
  const BodyMap({
    super.key,
    required this.side,
    this.intensity = const {},
    this.highlight,
    this.height = _designHeight,
  }) : _groupMuscles = const {};

  /// All muscles of [group] highlighted, on the side that shows them.
  BodyMap.group(MuscleGroup group, {super.key, this.height = _designHeight})
    : _groupMuscles = {
        for (final m in Muscle.values)
          if (groupOf(m) == group) m,
      },
      side = sideFor(Muscle.values.firstWhere((m) => groupOf(m) == group)),
      intensity = const {},
      highlight = null;

  final BodySide side;
  final Map<Muscle, double> intensity;
  final Muscle? highlight;
  final Set<Muscle> _groupMuscles;
  final double height;

  /// Muscles drawn in full accent.
  Set<Muscle> get highlighted => {..._groupMuscles, ?highlight};

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      width: height * _designWidth / _designHeight,
      child: CustomPaint(
        painter: BodyMapPainter(
          side: side,
          intensity: intensity,
          highlighted: highlighted,
          base: scheme.surfaceContainerHighest,
          outline: scheme.outlineVariant,
          accent: scheme.primary,
        ),
      ),
    );
  }
}

class BodyMapPainter extends CustomPainter {
  BodyMapPainter({
    required this.side,
    required this.intensity,
    required this.highlighted,
    required this.base,
    required this.outline,
    required this.accent,
  });

  final BodySide side;
  final Map<Muscle, double> intensity;
  final Set<Muscle> highlighted;
  final Color base;
  final Color outline;
  final Color accent;

  /// Ramp colour for step 0..5: outline colour blended toward the accent.
  Color stepColor(int step) => step <= 0
      ? outline
      : Color.alphaBlend(accent.withValues(alpha: step / 5), outline);

  Color colorFor(Muscle m) => highlighted.contains(m)
      ? accent
      : stepColor(intensityStep(intensity[m] ?? 0));

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.height / _designHeight;
    canvas.save();
    canvas.translate((size.width - _designWidth * scale) / 2, 0);
    canvas.scale(scale);

    final body = silhouetteFor(side);
    canvas.drawPath(body, Paint()..color = base);
    canvas.drawPath(
      body,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = (1 / scale).clamp(0.5, 2.5),
    );
    for (final r in regionsFor(side)) {
      canvas.drawPath(r.path, Paint()..color = colorFor(r.muscle));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BodyMapPainter old) =>
      old.side != side ||
      !mapEquals(old.intensity, intensity) ||
      !setEquals(old.highlighted, highlighted) ||
      old.base != base ||
      old.outline != outline ||
      old.accent != accent;
}

// ---------------------------------------------------------------------------
// Artwork. Shapes are drawn for the viewer's left half (x < 50) as point
// lists and mirrored across x = 50. Points are corner controls; the outline
// is smoothed through their midpoints.

final Float64List _mirrorMatrix = Float64List.fromList([
  -1, 0, 0, 0, //
  0, 1, 0, 0, //
  0, 0, 1, 0, //
  _designWidth, 0, 0, 1,
]);

/// [half] plus its mirror image across x = 50.
Path _mirrored(Path half) => Path()
  ..addPath(half, Offset.zero)
  ..addPath(half.transform(_mirrorMatrix), Offset.zero);

/// Closed smooth shape: quadratic curves between consecutive edge midpoints,
/// using each point in [xy] (flat x, y pairs) as the control point.
Path _shape(List<double> xy) {
  final pts = [for (var i = 0; i < xy.length; i += 2) Offset(xy[i], xy[i + 1])];
  Offset mid(int i) =>
      Offset.lerp(pts[i % pts.length], pts[(i + 1) % pts.length], 0.5)!;
  final p = Path()..moveTo(mid(0).dx, mid(0).dy);
  for (var i = 1; i <= pts.length; i++) {
    final c = pts[i % pts.length];
    final e = mid(i);
    p.quadraticBezierTo(c.dx, c.dy, e.dx, e.dy);
  }
  return p..close();
}

// dart format off
const List<double> _torso = [50, 30, 42, 35, 31, 39, 27, 44, 29, 60, 33, 74,
    35, 90, 33, 104, 32, 116, 40, 124, 50, 127];
const List<double> _upperArm = [30, 39, 23, 41, 20, 50, 19, 66, 18.5, 82,
    23, 87, 27.5, 84, 29.5, 66, 31, 50];
const List<double> _forearm = [18.5, 80, 15.5, 92, 15.5, 106, 17, 120,
    22, 121, 24.5, 106, 27.5, 92, 27.5, 82];
const List<double> _hand = [17, 118, 14.5, 126, 16.5, 134, 20, 135,
    22.5, 128, 22, 119];
const List<double> _thigh = [33, 100, 30, 116, 30.5, 140, 34, 164, 41, 167,
    46.5, 162, 48.5, 140, 49, 122];
const List<double> _lowerLeg = [34.5, 160, 32.5, 176, 34.5, 194, 37, 206,
    43, 206, 45, 194, 46.5, 176, 46, 160];
const List<double> _foot = [37, 203, 34, 212, 36, 215, 44.5, 215, 45, 210,
    43.5, 203];

const List<double> _forearmMuscle = [19, 87, 16.5, 97, 17.5, 112, 20.5, 113,
    23, 102, 26, 92, 25, 86];

final List<BodyRegion> _frontRegions = [
  _region(Muscle.neck, [44, 26, 44, 37, 49.5, 38.5, 49.5, 30]),
  _region(Muscle.shoulders, [31, 40, 24.5, 41.5, 21, 49, 21.5, 57, 24.5, 59,
      28, 52, 32.5, 45.5]),
  _region(Muscle.chest, [49, 42, 38, 42, 32.5, 46, 31, 54, 34, 61, 42, 64,
      49, 62]),
  _region(Muscle.biceps, [24.5, 61, 21.5, 68, 21, 79, 24, 83, 27, 80,
      28.5, 70, 28, 61.5]),
  _region(Muscle.forearms, _forearmMuscle),
  _region(Muscle.abdominals, [49, 66, 41.5, 66, 39, 78, 39.5, 94, 43, 104,
      49, 110]),
  _region(Muscle.abductors, [35, 94, 31.5, 104, 31, 118, 34, 125, 37, 112,
      37.5, 98]),
  _region(Muscle.quadriceps, [37, 114, 33, 126, 33, 144, 35.5, 158, 39.5, 161,
      43, 157, 43.5, 140, 42, 126]),
  _region(Muscle.adductors, [48.5, 121, 44, 119, 43.5, 130, 45.5, 146,
      48.5, 140]),
  _region(Muscle.calves, [35, 166, 33.8, 178, 35.5, 192, 39, 192, 39.5, 178,
      38.5, 166]),
  _region(Muscle.calves, [44.5, 166, 42, 176, 42.5, 191, 45.2, 188,
      46.2, 176]),
];

final List<BodyRegion> _backRegions = [
  _region(Muscle.traps, [49.5, 27, 46, 30, 43, 36, 33, 40.5, 40, 44, 45.5, 52,
      49.5, 64]),
  _region(Muscle.shoulders, [31, 40, 24.5, 41.5, 21, 49, 21.5, 56, 24, 58,
      28.5, 51, 32.5, 44.5]),
  _region(Muscle.triceps, [23.5, 59.5, 20.5, 67, 20, 79, 23.5, 84, 27, 81,
      28.5, 70, 27.5, 60]),
  _region(Muscle.forearms, _forearmMuscle),
  _region(Muscle.lats, [32.5, 48, 30.5, 58, 33.5, 72, 38, 86, 41.5, 90,
      43.5, 80, 42, 66, 43, 54]),
  _region(Muscle.middleBack, [49, 66, 45, 56, 44.5, 66, 46, 76, 49, 80]),
  _region(Muscle.lowerBack, [49, 83, 46, 79, 44, 88, 43.5, 98, 49, 105]),
  _region(Muscle.glutes, [49, 108, 41, 104, 34.5, 108, 31.5, 117, 33.5, 127,
      41, 131, 49, 128]),
  _region(Muscle.hamstrings, [34, 133, 33, 146, 35.5, 158, 40, 161, 45, 158,
      47, 146, 47.5, 134, 41, 135.5]),
  _region(Muscle.calves, [35.5, 166, 33.8, 177, 35.5, 188, 39.5, 192,
      40.5, 180, 39.5, 168]),
  _region(Muscle.calves, [41.5, 168, 41, 180, 42, 192, 45, 189, 46.2, 178,
      45, 166]),
];
// dart format on

BodyRegion _region(Muscle m, List<double> xy) =>
    BodyRegion(m, _mirrored(_shape(xy)));

final Path _silhouette = () {
  final head = Path()
    ..addOval(
      Rect.fromCenter(center: const Offset(50, 16), width: 19, height: 24),
    );
  final neck = Path()
    ..addRRect(RRect.fromLTRBR(44, 24, 56, 38, const Radius.circular(2)));
  var body = Path.combine(PathOperation.union, head, neck);
  for (final half in [
    _torso, _upperArm, _forearm, _hand, _thigh, _lowerLeg, _foot, //
  ]) {
    body = Path.combine(PathOperation.union, body, _mirrored(_shape(half)));
  }
  return body;
}();
