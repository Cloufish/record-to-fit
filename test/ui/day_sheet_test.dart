import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/ui/workout/calendar_section.dart';

void main() {
  testWidgets('Move to opens the picker when today is also planned', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting();
    // Wednesday 2026-11-04 and Friday the 6th are both planned.
    final today = DateTime(2026, 11, 4, 10);
    await tester.runAsync(
      () => PlanRepo(db, () => DateTime(2026, 11, 1, 9)).setWeeklyPattern({
        for (var w = 1; w <= 7; w++) w: PatternDay(planned: w == 3 || w == 5),
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          workoutClockProvider.overrideWithValue(() => today),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: CalendarSection())),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }

    await tester.tap(find.byKey(const Key('day-6')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('day-move')));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(db.close);
  });
}
