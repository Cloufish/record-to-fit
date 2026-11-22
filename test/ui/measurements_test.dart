import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/measurement_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/ui/progress/measurement_chart_screen.dart';
import 'package:record_to_fit/ui/progress/measurements_screen.dart';

void main() {
  testWidgets('log form saves only filled fields', (tester) async {
    final db = AppDatabase.forTesting();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: LogMeasurementsScreen()),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Waist (cm)'),
      '84.5',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Hips (cm)'),
      '0',
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
    // Hips = 0 is invalid: nothing is saved.
    expect(find.text('Enter a number above 0'), findsOneWidget);
    expect(
      await tester.runAsync(() => db.select(db.measurements).get()),
      isEmpty,
    );

    await tester.enterText(find.widgetWithText(TextFormField, 'Hips (cm)'), '');
    await tester.tap(find.text('Save'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    final rows = (await tester.runAsync(
      () => db.select(db.measurements).get(),
    ))!;
    expect(rows, hasLength(1));
    expect(rows.single.value, 84.5);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });

  testWidgets('chart with two entries on the same date does not throw', (
    tester,
  ) async {
    final db = AppDatabase.forTesting();
    final repo = MeasurementRepo(db);
    final waist = (await tester.runAsync(() => repo.watchActiveTypes().first))!
        .firstWhere((t) => t.name == 'Waist');
    await tester.runAsync(() async {
      await repo.record(waist.id, 84, DateTime(2026, 5, 1));
      await repo.record(waist.id, 85, DateTime(2026, 5, 1));
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(home: MeasurementChartScreen(typeId: waist.id)),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(find.byType(LineChart), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });
}
