import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/ui/progress/measurement_chart_screen.dart';

void main() {
  // The default test font is far wider than the app's.
  setUpAll(() async {
    final bytes = File('assets/fonts/Archivo.ttf').readAsBytesSync();
    await (FontLoader(
      'Archivo',
    )..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  });

  Future<void> pumpChart(WidgetTester tester, List<double> values) =>
      tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Archivo'),
          home: Scaffold(
            body: MeasurementSeriesChart(
              title: 'Body weight (kg)',
              dates: [
                for (var i = 0; i < values.length; i++)
                  DateTime(2026, 9, 21 + 7 * i),
              ],
              values: values,
              emptyText: '',
            ),
          ),
        ),
      );

  /// Where the axis labels are: dates (with a slash) or values.
  List<Rect> labels(WidgetTester tester, {required bool dates}) => [
    for (final e
        in find
            .descendant(
              of: find.byType(MeasurementLine),
              matching: find.byWidgetPredicate(
                (w) => w is Text && (w.data ?? '').contains('/') == dates,
              ),
            )
            .evaluate())
      tester.getRect(find.byWidget(e.widget)),
  ];

  for (final values in [
    [79.0, 78.5, 78.5, 78.0],
    [180.4, 181.35, 179.9, 180.05],
    [80.0, 80.0],
  ]) {
    testWidgets('value labels stay on one line without overlap: $values', (
      tester,
    ) async {
      await pumpChart(tester, values);
      final rects = labels(tester, dates: false)
        ..sort((a, b) => a.top.compareTo(b.top));
      expect(rects, isNotEmpty);
      final line = rects.map((r) => r.height).reduce((a, b) => a < b ? a : b);
      for (var i = 0; i < rects.length; i++) {
        expect(rects[i].height, lessThan(line * 1.5), reason: 'wrapped');
        if (i > 0) {
          expect(
            rects[i].top,
            greaterThanOrEqualTo(rects[i - 1].bottom - 0.5),
            reason: 'overlap',
          );
        }
      }
    });
  }

  testWidgets('dates mark the first, middle and last entry evenly', (
    tester,
  ) async {
    await pumpChart(tester, [79, 78.5, 78.5, 78, 78]);
    for (final date in ['21/9', '5/10', '19/10']) {
      expect(find.text(date), findsOneWidget);
    }
    expect(labels(tester, dates: true), hasLength(3));
  });
}
