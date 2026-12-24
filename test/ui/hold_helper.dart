import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/ui/common/hold_to_confirm_button.dart';
import 'package:record_to_fit/ui/workout/workout_summary_screen.dart';

/// Press and hold the workout's Finish button until it fires, then let go.
Future<void> holdFinish(WidgetTester t) async {
  final gesture = await t.startGesture(
    t.getCenter(find.byKey(const Key('finish-workout'))),
  );
  await t.pump(); // The hold animation starts on this frame.
  await t.pump(holdToConfirmDuration);
  await t.pump(const Duration(milliseconds: 50));
  await gesture.up();
  await t.pump();
}

/// The summary shown after Finish: check it is up, then close it with Done.
Future<void> closeSummary(
  WidgetTester t,
  Future<void> Function(WidgetTester) settle,
) async {
  final done = find.byKey(const Key('summary-done'));
  for (var i = 0; i < 5 && done.evaluate().isEmpty; i++) {
    await settle(t);
  }
  expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
  await t.ensureVisible(done);
  await t.pump();
  await t.tap(done);
  await settle(t);
}
