import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Where the tools in tool/ put the drawings.
String drawingAsset(String name) => 'assets/exercises/drawings/$name.svg';

/// The longest side every drawing file is written with, and the width of the
/// lines in it.
const _unitsPerSide = 1000.0;
const linePen = 8.0;

/// Thinner lines than this turn grey, in logical pixels.
const _thinnestLine = 0.9;

/// One frame of an exercise drawing. Reads only the plain SVG our own tools
/// write: `<path>` elements in relative m, l, c and z with whole numbers, where
/// white takes ink away and any other colour is ink.
class Drawing {
  Drawing._(this.size, this._layers);

  factory Drawing.parse(String svg) {
    final box = RegExp(r'viewBox="0 0 (\d+) (\d+)"').firstMatch(svg);
    if (box == null) throw const FormatException('Drawing without a viewBox');
    return Drawing._(Size(double.parse(box[1]!), double.parse(box[2]!)), [
      for (final m in RegExp(r'<path ([^>]*)/>').allMatches(svg))
        _Layer.parse(m[1]!),
    ]);
  }

  final Size size;
  final List<_Layer> _layers;

  /// The part of [size] this frame draws on.
  Rect get bounds => _layers
      .map((l) => l.path.getBounds())
      .reduce((a, b) => a.expandToInclude(b))
      .inflate(linePen)
      .intersect(Offset.zero & size);

  /// [bolder] is added to the width of the lines.
  void paint(Canvas canvas, {double bolder = 0}) {
    // White erases, so it must only reach this drawing and not what is behind.
    canvas.saveLayer(null, Paint());
    for (final layer in _layers) {
      layer.paint(canvas);
      if (bolder > 0 && layer.fill == true) {
        _Layer(layer.path, stroke: true, strokeWidth: bolder).paint(canvas);
      }
    }
    canvas.restore();
  }
}

class _Layer {
  _Layer(this.path, {this.fill, this.stroke, this.strokeWidth = 0});

  factory _Layer.parse(String attributes) {
    final a = {
      for (final m in RegExp(r'([\w-]+)="([^"]*)"').allMatches(attributes))
        m[1]!: m[2]!,
    };
    // Whether the colour is ink; null when the part is not painted at all.
    bool? ink(String? colour) => switch (colour) {
      null || 'none' => null,
      final c => c != '#fff',
    };
    return _Layer(
      _parsePath(a['d']!)
        ..fillType = a['fill-rule'] == 'evenodd'
            ? PathFillType.evenOdd
            : PathFillType.nonZero,
      fill: ink(a['fill']),
      stroke: ink(a['stroke']),
      strokeWidth: double.parse(a['stroke-width'] ?? '0'),
    );
  }

  final Path path;
  final bool? fill;
  final bool? stroke;
  final double strokeWidth;

  void paint(Canvas canvas) {
    Paint pen(bool ink) => Paint()
      ..color = const Color(0xFF000000)
      ..blendMode = ink ? BlendMode.srcOver : BlendMode.dstOut
      ..isAntiAlias = true;
    if (fill case final ink?) canvas.drawPath(path, pen(ink));
    if (stroke case final ink?) {
      canvas.drawPath(
        path,
        pen(ink)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }
}

Path _parsePath(String d) {
  final path = Path();
  final v = List.filled(6, 0.0);
  var i = 0;
  var command = 0;

  double number() {
    if (d.codeUnitAt(i) == 0x20) i++;
    var sign = 1;
    if (d.codeUnitAt(i) == 0x2D) {
      sign = -1;
      i++;
    }
    var n = 0;
    final start = i;
    while (i < d.length) {
      final digit = d.codeUnitAt(i) - 0x30;
      if (digit < 0 || digit > 9) break;
      n = n * 10 + digit;
      i++;
    }
    if (i == start) throw FormatException('Not a number', d, i);
    return (sign * n).toDouble();
  }

  while (i < d.length) {
    final c = d.codeUnitAt(i);
    if (c >= 0x61) {
      command = c;
      i++;
      if (command == 0x7A) {
        path.close();
        continue;
      }
    }
    switch (command) {
      case 0x6D: // m
        path.relativeMoveTo(number(), number());
      case 0x6C: // l
        path.relativeLineTo(number(), number());
      case 0x63: // c
        for (var k = 0; k < 6; k++) {
          v[k] = number();
        }
        path.relativeCubicTo(v[0], v[1], v[2], v[3], v[4], v[5]);
      default:
        throw FormatException('Unknown path command', d, i);
    }
  }
  return path;
}

/// A drawing as a black picture on nothing, ready to be tinted. Painting the
/// outlines once and keeping the pixels is what makes a page full of them
/// scroll well.
class DrawingImage extends ImageProvider<DrawingImage> {
  const DrawingImage(
    this.name, {
    required this.longestSide,
    this.cropped = false,
    this.thinnestLine = 0,
  });

  final String name;

  /// In physical pixels.
  final int longestSide;

  /// Cut to this frame alone, without the room its other frames need.
  final bool cropped;

  /// In physical pixels.
  final double thinnestLine;

  @override
  Future<DrawingImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(DrawingImage key, ImageDecoderCallback _) =>
      OneFrameImageStreamCompleter(_render());

  Future<ImageInfo> _render() async {
    final data = await rootBundle.load(drawingAsset(name));
    final drawing = Drawing.parse(ascii.decode(Uint8List.sublistView(data)));
    final area = cropped ? drawing.bounds : Offset.zero & drawing.size;
    final scale = longestSide / (cropped ? area.longestSide : _unitsPerSide);
    final recorder = ui.PictureRecorder();
    drawing.paint(
      Canvas(recorder)
        ..scale(scale)
        ..translate(-area.left, -area.top),
      bolder: thinnestLine / scale - linePen,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (area.width * scale).ceil(),
      (area.height * scale).ceil(),
    );
    picture.dispose();
    return ImageInfo(image: image, debugLabel: name);
  }

  @override
  bool operator ==(Object other) =>
      other is DrawingImage &&
      other.name == name &&
      other.longestSide == longestSide &&
      other.cropped == cropped &&
      other.thinnestLine == thinnestLine;

  @override
  int get hashCode => Object.hash(name, longestSide, cropped, thinnestLine);

  @override
  String toString() => 'DrawingImage($name, $longestSide px)';
}

/// One frame in the text colour of the theme, as large as the space allows.
class DrawingFrame extends StatelessWidget {
  const DrawingFrame(
    this.name, {
    super.key,
    required this.longestSide,
    this.cropped = false,
  });

  final String name;

  /// For a frame shown on its own: cut to the figure.
  final bool cropped;

  /// How large it is shown at most, in logical pixels.
  final double longestSide;

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return Image(
      image: DrawingImage(
        name,
        // In steps, so nearly equal sizes share one picture.
        longestSide: (longestSide * ratio / 32).ceil() * 32,
        cropped: cropped,
        thinnestLine: _thinnestLine * ratio,
      ),
      color: Theme.of(context).colorScheme.onSurface,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );
  }
}
