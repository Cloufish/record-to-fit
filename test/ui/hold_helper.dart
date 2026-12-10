import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/ui/common/hold_to_confirm_button.dart';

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
