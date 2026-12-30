import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/exercise_drawings.dart';
import 'package:record_to_fit/ui/common/exercise_drawing.dart';

const _dir = 'assets/exercises/drawings';

/// Alpha of the pixel in the middle of each quarter of a 20 x 20 picture.
Future<List<int>> _quarters(Drawing drawing, {double bolder = 0}) async {
  final recorder = ui.PictureRecorder();
  drawing.paint(Canvas(recorder), bolder: bolder);
  final image = await recorder.endRecording().toImage(20, 20);
  final bytes = (await image.toByteData())!;
  return [
    for (final (x, y) in [(5, 5), (15, 5), (5, 15), (15, 15)])
      bytes.getUint8((y * 20 + x) * 4 + 3),
  ];
}

void main() {
  test('ink is painted, white takes it away', () async {
    final drawing = Drawing.parse(
      '<svg viewBox="0 0 20 20">'
      '<path fill="#111" d="m0 0l20 0 0 20-20 0z"/>'
      '<path fill="#fff" d="m10 0l10 0 0 10-10 0z"/></svg>',
    );
    expect(drawing.size, const Size(20, 20));
    expect(await _quarters(drawing), [255, 0, 255, 255]);
  });

  test('curves, strokes and bolder lines', () async {
    final drawing = Drawing.parse(
      '<svg viewBox="0 0 20 20">'
      '<path fill="none" stroke="#111" stroke-width="4" d="m0 5l20 0"/>'
      '<path fill="#111" d="m0 15c5 0 15 0 20 0z"/></svg>',
    );
    expect(await _quarters(drawing), [255, 255, 0, 0]);
    expect(await _quarters(drawing, bolder: 4), [255, 255, 255, 255]);
  });

  test('a broken file is reported, not drawn wrong', () {
    expect(() => Drawing.parse('<svg/>'), throwsFormatException);
    expect(
      () => Drawing.parse(
        '<svg viewBox="0 0 9 9"><path fill="#111" d="m0 0q1 1 2 2"/></svg>',
      ),
      throwsFormatException,
    );
  });

  test('every library exercise has a drawing and every file is used', () {
    final ids = {
      for (final e in jsonDecode(
        File('assets/exercises/exercises.json').readAsStringSync(),
      ) as List)
        (e as Map)['id'],
    };
    expect(ids.difference(exerciseDrawings.keys.toSet()), isEmpty);
    // The rest are well-known names for the owner's own exercises.
    expect(exerciseDrawings.keys.toSet().difference(ids), {
      'Dead_Hang',
      'Parallette_Deficit_Push-Up',
      'Parallette_L-Sit',
      'Scapular_Push-Up',
      'Sphinx_Stretch',
      'Wrist_Mobility_Circles',
    });
    expect(
      exerciseDrawings.values.where((f) => f.isEmpty || f.length > 3),
      isEmpty,
    );
    expect(
      {for (final names in exerciseDrawings.values) ...names},
      {
        for (final f in Directory(_dir).listSync())
          if (f.path.endsWith('.svg'))
            f.uri.pathSegments.last.replaceAll('.svg', ''),
      },
    );
  });

  test('every file can be read, fills its box and names its source', () {
    for (final f in Directory(_dir).listSync().whereType<File>()) {
      if (!f.path.endsWith('.svg')) continue;
      final svg = f.readAsStringSync();
      final own = f.uri.pathSegments.last.startsWith('own-');
      expect(
        svg,
        contains(own ? 'Drawn for Record to Fit' : 'CC BY-SA 4.0'),
        reason: f.path,
      );
      final drawing = Drawing.parse(svg);
      expect(drawing.size.longestSide, closeTo(1000, 1), reason: f.path);
      // The frames share a box, so one alone may leave some of it empty.
      expect(drawing.bounds.longestSide, greaterThan(250), reason: f.path);
    }
  });

  testWidgets('a frame is tinted with the text colour and gets its pixels', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: DrawingFrame(
          exerciseDrawings['Barbell_Squat']!.first,
          longestSide: 200,
        ),
      ),
    );
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await t.pump();
    final raw = t.widget<RawImage>(find.byType(RawImage));
    expect(raw.image, isNotNull);
    expect(raw.color, ThemeData.dark().colorScheme.onSurface);
  });
}
