import 'dart:math';

/// One step of a path in absolute coordinates: `M` and `L` have 2 numbers, `C`
/// has 6 and `Z` none.
typedef PathStep = (String, List<double>);

final _token = RegExp(
  r'([MmLlHhVvCcSsQqTtAaZz])|([+-]?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)',
);

/// Reads SVG path data and reduces every command to `M`, `L`, `C` and `Z`.
List<PathStep> parseSvgPath(String d) {
  final out = <PathStep>[];
  final tokens = _Tokens(d);
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  double? cubicX, cubicY, quadX, quadY;
  String? command;

  while (tokens.hasMore) {
    command = tokens.command() ?? command;
    if (command == null) throw FormatException('No command in $d');
    final relative = command == command.toLowerCase();
    final dx = relative ? x : 0.0, dy = relative ? y : 0.0;
    double nx() => tokens.number() + dx;
    double ny() => tokens.number() + dy;
    double? nextCubicX, nextCubicY, nextQuadX, nextQuadY;

    void cubic(double a, double b, double c, double e, double f, double g) {
      out.add(('C', [a, b, c, e, f, g]));
      nextCubicX = c;
      nextCubicY = e;
      x = f;
      y = g;
    }

    void quad(double a, double b, double c, double e) {
      out.add((
        'C',
        [
          x + 2 / 3 * (a - x),
          y + 2 / 3 * (b - y),
          c + 2 / 3 * (a - c),
          e + 2 / 3 * (b - e),
          c,
          e,
        ],
      ));
      nextQuadX = a;
      nextQuadY = b;
      x = c;
      y = e;
    }

    switch (command.toUpperCase()) {
      case 'M':
        x = startX = nx();
        y = startY = ny();
        out.add(('M', [x, y]));
        // More pairs after a move are lines.
        command = relative ? 'l' : 'L';
      case 'L':
        x = nx();
        y = ny();
        out.add(('L', [x, y]));
      case 'H':
        x = nx();
        out.add(('L', [x, y]));
      case 'V':
        y = ny();
        out.add(('L', [x, y]));
      case 'C':
        cubic(nx(), ny(), nx(), ny(), nx(), ny());
      case 'S':
        cubic(
          cubicX == null ? x : 2 * x - cubicX,
          cubicY == null ? y : 2 * y - cubicY,
          nx(),
          ny(),
          nx(),
          ny(),
        );
      case 'Q':
        quad(nx(), ny(), nx(), ny());
      case 'T':
        quad(
          quadX == null ? x : 2 * x - quadX,
          quadY == null ? y : 2 * y - quadY,
          nx(),
          ny(),
        );
      case 'A':
        final rx = tokens.number(), ry = tokens.number();
        final rotation = tokens.number();
        final large = tokens.flag(), sweep = tokens.flag();
        final ex = nx(), ey = ny();
        for (final c in _arc(x, y, rx, ry, rotation, large, sweep, ex, ey)) {
          out.add(('C', c));
        }
        x = ex;
        y = ey;
      case 'Z':
        out.add(('Z', const []));
        x = startX;
        y = startY;
    }
    cubicX = nextCubicX;
    cubicY = nextCubicY;
    quadX = nextQuadX;
    quadY = nextQuadY;
  }
  return out;
}

class _Tokens {
  _Tokens(this._d);

  final String _d;
  int _at = 0;

  static bool _isSkipped(int c) =>
      c == 0x20 || c == 0x2C || c == 0x0A || c == 0x0D || c == 0x09;

  void _skip() {
    while (_at < _d.length && _isSkipped(_d.codeUnitAt(_at))) {
      _at++;
    }
  }

  bool get hasMore {
    _skip();
    return _at < _d.length;
  }

  /// The next command letter, or null when a number follows.
  String? command() {
    _skip();
    final m = _token.matchAsPrefix(_d, _at);
    if (m == null) throw FormatException('Unexpected character', _d, _at);
    if (m[1] == null) return null;
    _at = m.end;
    return m[1];
  }

  double number() {
    _skip();
    final m = _token.matchAsPrefix(_d, _at);
    if (m == null || m[2] == null) {
      throw FormatException('Expected a number', _d, _at);
    }
    _at = m.end;
    return double.parse(m[2]!);
  }

  /// Arc flags may be written without a separator, as in `a1 1 0 01.5.5`.
  bool flag() {
    _skip();
    return _d[_at++] == '1';
  }
}

/// An elliptical arc as cubic curves (SVG implementation notes, F.6).
List<List<double>> _arc(
  double x1,
  double y1,
  double rx,
  double ry,
  double degrees,
  bool large,
  bool sweep,
  double x2,
  double y2,
) {
  if (x1 == x2 && y1 == y2) return const [];
  rx = rx.abs();
  ry = ry.abs();
  if (rx == 0 || ry == 0) {
    return [
      [x1, y1, x2, y2, x2, y2],
    ];
  }
  final phi = degrees * pi / 180, cosPhi = cos(phi), sinPhi = sin(phi);
  final mx = (x1 - x2) / 2, my = (y1 - y2) / 2;
  final px = cosPhi * mx + sinPhi * my, py = -sinPhi * mx + cosPhi * my;
  final scale = px * px / (rx * rx) + py * py / (ry * ry);
  if (scale > 1) {
    rx *= sqrt(scale);
    ry *= sqrt(scale);
  }
  final top = rx * rx * ry * ry - rx * rx * py * py - ry * ry * px * px;
  final root = sqrt(max(0, top / (rx * rx * py * py + ry * ry * px * px)));
  final k = large == sweep ? -root : root;
  final cxp = k * rx * py / ry, cyp = -k * ry * px / rx;
  final cx = cosPhi * cxp - sinPhi * cyp + (x1 + x2) / 2;
  final cy = sinPhi * cxp + cosPhi * cyp + (y1 + y2) / 2;
  final from = atan2((py - cyp) / ry, (px - cxp) / rx);
  var sweepAngle = atan2((-py - cyp) / ry, (-px - cxp) / rx) - from;
  if (sweep && sweepAngle < 0) sweepAngle += 2 * pi;
  if (!sweep && sweepAngle > 0) sweepAngle -= 2 * pi;

  final parts = max(1, (sweepAngle.abs() / (pi / 2)).ceil());
  final step = sweepAngle / parts, t = 4 / 3 * tan(step / 4);
  List<double> at(double ux, double uy) => [
    cx + rx * ux * cosPhi - ry * uy * sinPhi,
    cy + rx * ux * sinPhi + ry * uy * cosPhi,
  ];
  return [
    for (var i = 0; i < parts; i++)
      () {
        final a = from + i * step, b = a + step;
        return [
          ...at(cos(a) - t * sin(a), sin(a) + t * cos(a)),
          ...at(cos(b) + t * sin(b), sin(b) - t * cos(b)),
          ...at(cos(b), sin(b)),
        ];
      }(),
  ];
}
